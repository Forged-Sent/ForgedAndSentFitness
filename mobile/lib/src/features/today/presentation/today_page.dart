import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/date_text.dart';
import '../../../core/local_date.dart';
import '../../../design/fs_box_row.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_card.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_hero_header.dart';
import '../../../design/fs_label_caps.dart';
import '../../../design/fs_progress_ring.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../../devotional/domain/devotional.dart';
import '../../devotional/presentation/verse_in_two_translations.dart';
import '../../settings/application/preview_points_provider.dart';
import '../domain/completion_event.dart';
import '../domain/day_box.dart';
import '../domain/first_orders.dart';
import 'full_day_dialog.dart';
import 'sit_out_control.dart';
import 'personal_habits_model.dart';
import 'today_view_model.dart';
import 'your_two_card.dart';

/// What every screen says where nothing is kept after the app closes: the
/// web preview, or a phone whose storage could not be opened.
const String notSavedNotice = 'Nothing you check here is saved.';

/// What stands beside point values wherever they are shown (decision Q5).
const String previewPointsNotice = 'Points: preview, not official';

/// The line under the boxes once every box he could check today is, in the
/// words of decision `2026-12-06-today-mission-complete`. A box that is not
/// active yet does not count for it; what the ring beside it counts is the
/// open record `2026-12-15-today-ring-counts-boxes-not-active-yet`.
const String fullDayNotice = 'Every box checked today.';

/// The line of grace on a day after one he missed.
const String graceLine = 'Grace for yesterday. Today is a new start.';

/// "+2 pts", "+1 pt".
String pointsLabel(int points) => '+$points ${points == 1 ? 'pt' : 'pts'}';

/// The streak line in Today's header. Decision Q6: the streak counts days
/// with the devotional done, so the prototype's "Full-day streak" wording
/// is not used.
String streakLine(int days) => days > 0
    ? 'Streak: $days ${days == 1 ? 'day' : 'days'}'
    : 'Start today. Grace for yesterday.';

/// Today: the date, the mission line, the progress ring and the day's
/// boxes. Two boxes are live: the devotional, which opens the day's
/// reading, and the workout, which opens Train and checks itself when a
/// workout is finished there. On a day his plan holds no workout the
/// workout box says so ("Rest day", "Plan starts Monday", "Plan complete")
/// and is not a to-do.
class TodayPage extends ConsumerStatefulWidget {
  const TodayPage({
    super.key,
    required this.onOpenDevotional,
    required this.onOpenSettings,
    required this.onOpenTrain,
    required this.onNewJournalEntry,
  });

  final VoidCallback onOpenDevotional;
  final VoidCallback onOpenSettings;

  /// Opens the Train tab, where a workout is started and finished.
  final VoidCallback onOpenTrain;

  /// Opens a new private journal entry, from the pen in the header.
  final VoidCallback onNewJournalEntry;

  @override
  ConsumerState<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends ConsumerState<TodayPage> {
  /// The days the full-day dialog was shown on, or was found to have been,
  /// since this page was opened.
  final Set<LocalDate> _fullDaysOn = <LocalDate>{};

  /// Identifies the active full-day offer while it is checked or displayed.
  Object? _fullDayOffer;

  /// True if another day was full while [_fullDayOffer] was.
  bool _anotherFullDay = false;

  /// Whether Today is what he is looking at, as the page was last built:
  /// false while another tab is open, or a page or a dialog over this one.
  /// Either change builds the page again.
  bool _onScreen = false;
  final _scroll = ScrollController();
  final _pointers = <int>{};
  FocusNode? _rolloverFocus;
  FocusNode? _rolloverFallbackFocus;
  double? _rolloverOffset;
  LocalStore? _rolloverStore;
  LocalDate? _rolloverDate;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Shows the full-day dialog, once a day, while he is looking at Today: he
  /// checks the last box on another page, the reading or a workout, and the
  /// dialog waits until he is back. If he has gone on to another page by the
  /// time the answer is there, it is not shown there, and waits again. So it
  /// does if it cannot be read whether it was shown: it is asked again the
  /// next time he comes to Today.
  Future<void> _offerFullDay(TodayView offered) async {
    if (!mounted || !offered.belongsTo(ref.read(localStoreProvider))) return;
    final day = offered.date;
    final store = offered.store;
    if (_fullDaysOn.contains(day)) return;
    if (_fullDayOffer != null) {
      _anotherFullDay = true;
      return;
    }
    final offer = _fullDayOffer = Object();

    bool isCurrent() =>
        mounted &&
        identical(_fullDayOffer, offer) &&
        offered.belongsTo(ref.read(localStoreProvider));
    try {
      final model = ref.read(todayViewModelProvider.notifier);
      final ({String line, Devotional? verse})? toShow;
      try {
        toShow = await model.fullDayToShow(store, day);
      } catch (_) {
        return;
      }
      if (!isCurrent()) return;
      if (toShow == null) {
        _fullDaysOn.add(day);
        return;
      }
      // He may have cleared a box since. The store knows it first.
      final shown = ref.read(todayViewModelProvider).value;
      try {
        if (shown == null ||
            !shown.belongsTo(store) ||
            shown.date != day ||
            !await model.stillFull(shown)) {
          return;
        }
      } catch (_) {
        return;
      }
      if (!isCurrent()) return;
      // A tap on another tab, or a page, may have come a moment ago: the
      // next frame draws it, and this page then knows it is not looked at.
      await WidgetsBinding.instance.endOfFrame;
      if (!isCurrent()) return;
      final now = ref.read(todayViewModelProvider);
      final view = now.value;
      if (!_onScreen ||
          // The day is being read again: the page is built again after that,
          // and offers it then if it is still full.
          now.isLoading ||
          now.hasError ||
          view == null ||
          !view.belongsTo(store) ||
          view.date != day ||
          !view.fullDay ||
          // The clock itself: the page hears of midnight a moment later.
          LocalDate.of(ref.read(clockProvider).now()) != day) {
        return;
      }
      _fullDaysOn.add(day);
      await showFullDayDialog(
        context,
        store: store,
        line: toShow.line,
        verse: toShow.verse,
        // Remembered once it stands on the screen, not before: an app
        // stopped in between shows it the next time.
        onShown: () {
          if (isCurrent()) unawaited(model.markFullDayShown(store, day));
        },
      );
      // He closed it, maybe while it was still coming up: once that day.
      if (isCurrent()) await model.markFullDayShown(store, day);
    } finally {
      if (identical(_fullDayOffer, offer)) {
        _fullDayOffer = null;
        if (_anotherFullDay && mounted) {
          // Built again, the page offers the day that is on it now.
          setState(() => _anotherFullDay = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<LocalStore>(localStoreProvider, (previous, next) {
      if (identical(previous, next)) return;
      _fullDaysOn.clear();
      _fullDayOffer = null;
      _anotherFullDay = false;
      _rolloverFocus = null;
      _rolloverOffset = null;
      _rolloverStore = null;
      _rolloverDate = null;
    });
    final today = ref.watch(todayDateProvider);
    final store = ref.watch(localStoreProvider);
    final state = ref.watch(todayViewModelProvider);
    final habitsModel = ref.watch(personalHabitsModelProvider);
    final habitState = ref.watch(personalHabitsProvider(habitsModel));
    final habits = habitState.hasError ? null : habitState.value;
    final wasOnScreen = _onScreen;
    _onScreen =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    if (_onScreen && !wasOnScreen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !identical(store, ref.read(localStoreProvider))) return;
        ref.read(todayViewModelProvider.notifier).askAgainForFirstOrders();
      });
    }
    // Retain a same-day view during refresh; on a day change show loading
    // until the new program and the personal counts share the same date.
    final failed = !state.isLoading && state.hasError;
    final last = state.value;
    final view = last != null && last.belongsTo(store) && last.date == today
        ? last
        : null;
    final held =
        view == null &&
        state.isLoading &&
        last != null &&
        last.belongsTo(store) &&
        last.date != today;
    final snapshot = view ?? (held ? last : null);
    if (held && _rolloverDate != today) {
      _rolloverDate = today;
      _rolloverStore = store;
      _rolloverOffset = _scroll.hasClients ? _scroll.offset : null;
      final focused = FocusManager.instance.primaryFocus;
      final focusContext = focused?.context;
      _rolloverFocus =
          _onScreen &&
              focusContext != null &&
              focusContext.findAncestorWidgetOfExactType<TodayPage>() != null
          ? focused
          : null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _rolloverDate == today &&
            identical(_rolloverStore, store)) {
          _rolloverFallbackFocus = FocusManager.instance.primaryFocus;
        }
      });
      for (final pointer in _pointers.toList()) {
        GestureBinding.instance.cancelPointer(pointer);
      }
    }
    if (view != null &&
        _rolloverDate == today &&
        identical(_rolloverStore, store)) {
      final offset = _rolloverOffset;
      final focus = _rolloverFocus;
      final fallbackFocus = _rolloverFallbackFocus;
      _rolloverFallbackFocus = null;
      _rolloverDate = null;
      _rolloverStore = null;
      _rolloverOffset = null;
      _rolloverFocus = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !_onScreen ||
            !identical(store, ref.read(localStoreProvider)) ||
            ref.read(todayDateProvider) != today ||
            !identical(view, ref.read(todayViewModelProvider).value))
          return;
        if (offset != null && _scroll.hasClients) {
          _scroll.jumpTo(offset.clamp(0.0, _scroll.position.maxScrollExtent));
        }
        if (focus != null &&
            focus.context != null &&
            focus.canRequestFocus &&
            (identical(FocusManager.instance.primaryFocus, fallbackFocus) ||
                identical(FocusManager.instance.primaryFocus, focus) ||
                focus.ancestors.contains(FocusManager.instance.primaryFocus))) {
          focus.requestFocus();
        }
      });
    }
    if (failed) {
      _rolloverDate = null;
      _rolloverStore = null;
      _rolloverFocus = null;
      _rolloverOffset = null;
    }

    bool isCurrentView(TodayView shown) =>
        mounted &&
        shown.belongsTo(ref.read(localStoreProvider)) &&
        shown.date == ref.read(todayDateProvider) &&
        identical(shown, ref.read(todayViewModelProvider).value);

    void openBox(TodayView shown, VoidCallback open) {
      if (isCurrentView(shown)) open();
    }

    void retry() {
      if (!mounted || !identical(store, ref.read(localStoreProvider))) return;
      final current = ref.read(todayViewModelProvider);
      if (!current.isLoading && current.hasError) {
        ref.read(todayViewModelProvider.notifier).retry();
      }
    }

    final date = view?.date ?? today;
    final streakDays = view?.streakDays;
    if (view != null && view.date == today && view.fullDay && _onScreen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (isCurrentView(view)) unawaited(_offerFullDay(view));
      });
    }

    return Listener(
      onPointerDown: (event) {
        if (_rolloverDate != null) {
          _rolloverFocus = null;
          _rolloverOffset = null;
        }
        _pointers.add(event.pointer);
      },
      onPointerUp: (event) => _pointers.remove(event.pointer),
      onPointerCancel: (event) => _pointers.remove(event.pointer),
      child: ListView(
        controller: _scroll,
        padding: EdgeInsets.zero,
        children: <Widget>[
          FsHeroHeader(
            large: true,
            kicker: heroDateLine(date),
            note: streakDays == null ? null : streakLine(streakDays),
            title: 'Today’s Mission',
            subtitle: view?.missionLine,
            actions: <FsHeroAction>[
              const FsHeroAction(
                FsHeroActionKind.search,
                label: 'Search how the app works',
              ),
              const FsHeroAction(
                FsHeroActionKind.help,
                label: 'How this page works',
              ),
              FsHeroAction(
                FsHeroActionKind.journal,
                label: 'New journal entry',
                onPressed: widget.onNewJournalEntry,
              ),
              const FsHeroAction(FsHeroActionKind.tags, label: 'Tags'),
              FsHeroAction(
                FsHeroActionKind.profile,
                label: 'Settings',
                onPressed: widget.onOpenSettings,
              ),
            ],
          ),
          if (snapshot != null)
            Visibility(
              visible: !held,
              maintainState: true,
              child: _ProgressPanel(
                view: snapshot,
                personalDone: habits?.checkedOn(snapshot.date) ?? 0,
                personalTotal: habits?.count ?? 0,
                habitsUnavailable: habitState.hasError,
              ),
            ),
          _KeepTodayContent(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                FsSpacing.page,
                FsSpacing.block,
                FsSpacing.page,
                FsSpacing.pageBottom,
              ),
              child: snapshot != null
                  ? Stack(
                      children: [
                        Visibility(
                          visible: !held,
                          maintainState: true,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              if (snapshot.graceVerse
                                  case final verse?) ...<Widget>[
                                // A new day's card is a new one: its verse opens in
                                // the BSB again.
                                KeyedSubtree(
                                  key: ValueKey<LocalDate>(snapshot.date),
                                  child: _GraceCard(verse: verse),
                                ),
                                const SizedBox(height: FsSpacing.block),
                              ],
                              if (snapshot.firstOrders.isNotEmpty) ...<Widget>[
                                _FirstOrdersCard(
                                  key: ObjectKey(store),
                                  steps: snapshot.firstOrders,
                                  onOpenDevotional: () => openBox(
                                    snapshot,
                                    widget.onOpenDevotional,
                                  ),
                                  onOpenTrain: () =>
                                      openBox(snapshot, widget.onOpenTrain),
                                  onClose: () async {
                                    if (!isCurrentView(snapshot)) return true;
                                    return ref
                                        .read(todayViewModelProvider.notifier)
                                        .closeFirstOrders(store);
                                  },
                                ),
                                const SizedBox(height: FsSpacing.block),
                              ],
                              _BoxesCard(
                                view: snapshot,
                                onOpenDevotional: () =>
                                    openBox(snapshot, widget.onOpenDevotional),
                                onOpenTrain: () =>
                                    openBox(snapshot, widget.onOpenTrain),
                              ),
                            ],
                          ),
                        ),
                        if (held) const _LoadingCard(),
                      ],
                    )
                  : failed
                  ? _LoadFailedCard(onRetry: retry)
                  : const _LoadingCard(),
            ),
          ),
          if (view != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FsSpacing.page,
                0,
                FsSpacing.page,
                FsSpacing.pageBottom,
              ),
              child: SitOutControl(
                key: ObjectKey(store),
                view: view,
                today: today,
              ),
            ),
          // Retain the day-change notice while the new program is loading.
          // Hidden habit controls must also leave keyboard traversal.
          Visibility(
            key: ObjectKey(habitsModel),
            visible: view != null,
            maintainState: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                FsSpacing.page,
                0,
                FsSpacing.page,
                FsSpacing.pageBottom,
              ),
              child: YourTwoCard(
                key: ObjectKey(habitsModel),
                day: date,
                model: habitsModel,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KeepTodayContent extends StatefulWidget {
  const _KeepTodayContent({required this.child});
  final Widget child;
  @override
  State<_KeepTodayContent> createState() => _KeepTodayContentState();
}

class _KeepTodayContentState extends State<_KeepTodayContent>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// The dark panel under the header: the ring, then one line per group of
/// boxes and the streak. The prototype's `.ready`, without its week-points
/// line: the app computes no totals (decision Q5).
class _ProgressPanel extends StatelessWidget {
  const _ProgressPanel({
    required this.view,
    required this.personalDone,
    required this.personalTotal,
    required this.habitsUnavailable,
  });

  final TodayView view;
  final int personalDone;
  final int personalTotal;
  final bool habitsUnavailable;

  @override
  Widget build(BuildContext context) {
    final streakDays = view.streakDays;
    final ringDone = view.doneCount + personalDone;
    final ringTotal = view.total + personalTotal;
    final rows = <(String, String)>[
      for (final category in BoxCategory.values)
        (
          category.label,
          '${view.countsFor(category).done} of '
              '${view.countsFor(category).total}',
        ),
      (
        'Streak',
        streakDays == null
            ? 'Unavailable'
            : '$streakDays ${streakDays == 1 ? 'day' : 'days'}',
      ),
    ];

    return ColoredBox(
      color: FsColors.panel,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: FsSpacing.page,
          vertical: 12,
        ),
        child: Row(
          children: <Widget>[
            FsProgressRing(
              done: ringDone,
              total: ringTotal,
              caption: habitsUnavailable ? 'Program' : 'Boxes',
              semanticLabel: habitsUnavailable
                  ? '$ringDone of $ringTotal program boxes done today. '
                        'Habits unavailable.'
                  : '$ringDone of $ringTotal boxes done today',
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (var i = 0; i < rows.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(height: 5),
                    MergeSemantics(
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: FsLabelCaps(
                              rows[i].$1,
                              style: FsText.stat,
                              color: FsColors.heroInk,
                            ),
                          ),
                          const SizedBox(width: 12),
                          FsLabelCaps(
                            rows[i].$2,
                            style: FsText.stat,
                            color: FsColors.ringValue,
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Above the boxes on a day after one he missed: a line of grace and a
/// verse. It asks nothing of him and changes no count.
class _GraceCard extends StatelessWidget {
  const _GraceCard({required this.verse});

  /// The bundled reading the verse is from.
  final Devotional verse;

  @override
  Widget build(BuildContext context) {
    return FsCard(
      key: const ValueKey<String>('fs-grace'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            graceLine,
            style: FsText.body.copyWith(color: FsColors.of(context).text),
          ),
          const SizedBox(height: 10),
          VerseInTwoTranslations(reading: verse),
        ],
      ),
    );
  }
}

/// "First orders": what a new man can do first, above his boxes. Each step
/// opens its place and checks itself when it is done. He can close the list,
/// and it goes by itself when every step it shows is done.
class _FirstOrdersCard extends StatefulWidget {
  const _FirstOrdersCard({
    super.key,
    required this.steps,
    required this.onOpenDevotional,
    required this.onOpenTrain,
    required this.onClose,
  });

  final List<({FirstOrder order, bool done})> steps;
  final VoidCallback onOpenDevotional;
  final VoidCallback onOpenTrain;

  /// Puts the list away for good. False if that could not be stored.
  final Future<bool> Function() onClose;

  @override
  State<_FirstOrdersCard> createState() => _FirstOrdersCardState();
}

class _FirstOrdersCardState extends State<_FirstOrdersCard> {
  bool _closeFailed = false;

  Future<void> _close() async {
    final closed = await widget.onClose();
    if (mounted && closed == _closeFailed) {
      setState(() => _closeFailed = !closed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return FsCard(
      key: const ValueKey<String>('fs-first-orders'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const FsSectionHead(title: 'First orders'),
          for (final (:order, :done) in widget.steps) ...<Widget>[
            const SizedBox(height: FsSectionSpacing.rows),
            FsBoxRow(
              key: ValueKey<String>('fs-first-order-${order.name}'),
              command: order.command,
              title: order.title,
              subtitle: done
                  ? 'Done'
                  : switch (order) {
                      FirstOrder.devotional => 'Tap to open today’s reading',
                      FirstOrder.workout => 'Tap to open Train',
                    },
              checked: done,
              showChevron: true,
              onTap: switch (order) {
                FirstOrder.devotional => widget.onOpenDevotional,
                FirstOrder.workout => widget.onOpenTrain,
              },
            ),
          ],
          const SizedBox(height: FsSectionSpacing.rows),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            // A stop of its own for a screen reader, apart from the heading.
            child: Semantics(
              container: true,
              child: FsButton.mini(
                key: const ValueKey<String>('fs-first-orders-close'),
                label: 'Close',
                semanticLabel: 'Close first orders',
                onPressed: _close,
              ),
            ),
          ),
          if (_closeFailed) ...<Widget>[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                'That did not save. Try again.',
                key: const ValueKey<String>('fs-first-orders-failed'),
                style: FsText.bodySmall.copyWith(color: colors.danger),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BoxesCard extends ConsumerWidget {
  const _BoxesCard({
    required this.view,
    required this.onOpenDevotional,
    required this.onOpenTrain,
  });

  final TodayView view;
  final VoidCallback onOpenDevotional;
  final VoidCallback onOpenTrain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(localStoreProvider);
    final preference = ref.watch(previewPointsProvider(store));
    final showPoints =
        !preference.isLoading &&
        !preference.hasError &&
        preference.value == true;
    final colors = FsColors.of(context);
    final reading = view.reading;

    return FsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FsSectionHead(
            title: 'Today’s boxes',
            trailing: FsTally(
              done: view.doneCount,
              total: view.total,
              semanticLabel: '${view.doneCount} of ${view.total} done',
            ),
          ),
          const SizedBox(height: FsSectionSpacing.headToMeter),
          FsMeter(fraction: view.total == 0 ? 0 : view.doneCount / view.total),
          const SizedBox(height: FsSectionSpacing.meterToContent),
          if (!view.durable) ...<Widget>[
            Text(
              notSavedNotice,
              style: FsText.bodySmall.copyWith(color: colors.danger),
            ),
            const SizedBox(height: FsSectionSpacing.rows),
          ],
          if (showPoints) ...<Widget>[
            FsLabelCaps(
              previewPointsNotice,
              style: FsText.kicker,
              color: colors.textMuted,
            ),
            const SizedBox(height: FsSectionSpacing.rows),
          ],
          for (var i = 0; i < view.boxes.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: FsSectionSpacing.rows),
            _row(view.boxes[i], reading?.reference, showPoints),
          ],
          if (view.fullDay) ...<Widget>[
            const SizedBox(height: FsSectionSpacing.rows),
            Text(
              fullDayNotice,
              key: const ValueKey<String>('fs-full-day'),
              style: FsText.body.copyWith(color: colors.highlight),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(BoxView boxView, String? reference, bool showPoints) {
    final box = boxView.box;
    final points = showPoints ? pointsLabel(box.previewPoints) : null;
    if (!box.active) {
      return FsBoxRow(
        key: ValueKey<String>('fs-box-${box.id}'),
        command: box.command,
        title: box.title,
        subtitle: 'Not active yet',
        checked: false,
        points: points,
        onTap: null,
      );
    }
    final noWorkout = boxView.noWorkout;
    if (noWorkout != null) {
      // His plan holds no workout today: nothing to do, so nothing to tap,
      // no point value beside it, and the counts above leave it out.
      return FsBoxRow(
        key: ValueKey<String>('fs-box-${box.id}'),
        command: box.command,
        title: box.title,
        subtitle: noWorkout,
        checked: false,
        onTap: null,
      );
    }
    if (box.item == DayItems.workout) {
      // The prototype's "auto" box: a tap never checks it. It is checked
      // by finishing a workout, so the tap leads to where that is done.
      return FsBoxRow(
        key: ValueKey<String>('fs-box-${box.id}'),
        command: box.command,
        title: box.title,
        subtitle: boxView.done
            ? 'Finished in Train'
            : 'Checks itself when you finish a workout',
        checked: boxView.done,
        points: points,
        showChevron: true,
        onTap: onOpenTrain,
      );
    }
    return FsBoxRow(
      key: ValueKey<String>('fs-box-${box.id}'),
      command: box.command,
      title: box.title,
      subtitle: boxView.done
          ? 'Read today'
          : reference == null
          ? 'Tap to open today’s reading'
          : '$reference. Tap to open today’s reading',
      checked: boxView.done,
      points: points,
      showChevron: true,
      onTap: onOpenDevotional,
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    return FsCard(
      child: Text(
        'Loading today…',
        style: FsText.body.copyWith(color: FsColors.of(context).textMuted),
      ),
    );
  }
}

class _LoadFailedCard extends StatelessWidget {
  const _LoadFailedCard({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return FsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Today could not be loaded.',
            style: FsText.body.copyWith(color: colors.text),
          ),
          const SizedBox(height: 14),
          FsButton.ghost(label: 'Try again', onPressed: onRetry),
        ],
      ),
    );
  }
}
