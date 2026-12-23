import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/local_date.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_card.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_hero_header.dart';
import '../../../design/fs_number_field.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../../today/presentation/today_page.dart' show notSavedNotice;
import '../domain/fuel_day.dart';
import 'fuel_view_model.dart';

/// What Fuel says when a change could not be saved.
const String fuelNotSavedNotice = 'That did not save. Try again.';

/// What Fuel says when the day turned before he tapped.
const String fuelNewDayNotice = 'It is a new day. Nothing was changed.';

/// What Fuel says when a change he made before midnight could not be saved
/// and the answer came after it. It does not ask him to try again: the page
/// shows the new day now, and a try would change that one.
const String fuelLateFailureNotice =
    'A change you made before midnight did not save. Today is not changed.';

/// The Fuel tab: today's water and a private "Fasting today" switch.
///
/// Built ahead on the open records `2026-12-05-fuel-first-release` (B) and
/// `2026-12-05-fuel-water-goal` (A). It gives no advice about water, food
/// or fasting.
class FuelPage extends ConsumerStatefulWidget {
  const FuelPage({
    super.key,
    required this.title,
    required this.kicker,
    required this.actions,
    required this.onSetGoal,
  });

  final String title;
  final String kicker;
  final List<FsHeroAction> actions;

  /// Opens Settings, where he sets his water goal.
  final VoidCallback onSetGoal;

  @override
  ConsumerState<FuelPage> createState() => _FuelPageState();
}

class _FuelPageState extends ConsumerState<FuelPage> {
  /// How many ounces are in the box, not yet added, and the day the page
  /// showed when he typed them: they are not carried into another day.
  double? _typed;
  LocalDate? _typedOn;

  /// Which typing the amount in the box is: one more each time he types, and
  /// after it is added. An "Add" of an earlier one does nothing.
  int _draft = 0;

  /// The store the page last showed. Another one is another man's: what was
  /// typed and said for the first is not carried over.
  LocalStore? _store;

  /// Counts the amounts added from the box: a new box, empty, after each.
  int _added = 0;

  /// Changes on their way to the store. Taps on "+8" and "-8" are all
  /// taken, one after the other; the box and the switch wait their turn.
  int _pending = 0;
  bool get _saving => _pending > 0;

  /// What went wrong with his water, and with his fast, or null. Each stays
  /// until a change of the same kind made after it is saved.
  ///
  /// Each is kept with the day it is said on, and shown on that day only:
  /// what went wrong yesterday does not stand over today.
  ({String text, LocalDate on})? _waterProblem;
  ({String text, LocalDate on})? _fastProblem;

  /// How many changes have gone wrong.
  int _failures = 0;

  Future<void> _change(
    Future<FuelChange> Function(FuelViewModel fuel) change, {
    required bool water,
    int? draft,
  }) async {
    // The amount in the box is added once, however fast he taps "Add".
    if (draft != null && (_saving || draft != _draft)) return;
    final store = _store;
    final failures = _failures;
    // The day the page shows as he taps: the day the change is for.
    final tappedOn = ref.read(todayDateProvider);
    setState(() => _pending++);
    final result = await change(ref.read(fuelViewModelProvider.notifier));
    if (!mounted || !identical(store, _store)) return;
    // The day it is now, by the clock: the day the answer is said on. The
    // page may not have been told of midnight yet; it is told here, so the
    // answer is not said over a day that is over.
    final today = LocalDate.of(ref.read(clockProvider).now());
    if (today != ref.read(todayDateProvider)) {
      ref.read(todayDateProvider.notifier).refresh();
    }
    setState(() {
      _pending--;
      final text = switch (result) {
        FuelChange.saved || FuelChange.notHis => null,
        FuelChange.newDay => fuelNewDayNotice,
        // Midnight passed while it was on its way: "Try again" would
        // change the new day.
        FuelChange.failed =>
          today == tappedOn ? fuelNotSavedNotice : fuelLateFailureNotice,
      };
      final problem = text == null ? null : (text: text, on: today);
      if (problem != null) _failures++;
      // A saved change clears what went wrong before he made it, not what
      // went wrong since.
      if (problem != null || failures == _failures) {
        if (water) {
          _waterProblem = problem;
        } else {
          _fastProblem = problem;
        }
      }
      // Only what was added is cleared, not what he has typed since.
      if (result == FuelChange.saved && draft == _draft) {
        _typed = null;
        _added++;
        _draft++;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fuelViewModelProvider);
    // While a change is on its way the last view stays on screen, but never
    // into the next day: his water yesterday is not today's.
    // Nor is another man's: with another store the page starts afresh.
    final store = ref.watch(localStoreProvider);
    if (!identical(store, _store)) {
      _store = store;
      _typed = null;
      _draft++;
      _added++;
      _pending = 0;
      _waterProblem = _fastProblem = null;
    }
    final last = state.value;
    final view =
        last?.date == ref.watch(todayDateProvider) &&
            last?.ownerId == store.ownerId
        ? last
        : null;
    return ListView(
      padding: EdgeInsets.zero,
      children: <Widget>[
        FsHeroHeader(
          kicker: widget.kicker,
          title: widget.title,
          actions: widget.actions,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            FsSpacing.page,
            FsSpacing.block,
            FsSpacing.page,
            FsSpacing.pageBottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // What a tap came to is said also while the day is being
              // read or cannot be: the cards that say it are not there.
              if (state.hasError || view == null) ...<Widget>[
                _problemLine(context, water: true),
                _problemLine(context, water: false),
              ],
              if (state.hasError)
                _failedCard(context)
              else if (view != null) ...<Widget>[
                _waterCard(context, view),
                const SizedBox(height: FsSpacing.block),
                _fastingCard(context, view),
              ] else
                FsCard(
                  child: Text(
                    'Loading…',
                    style: FsText.body.copyWith(
                      color: FsColors.of(context).textMuted,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _problemLine(BuildContext context, {required bool water}) {
    final said = water ? _waterProblem : _fastProblem;
    // Said on another day than the one on screen: not this day's.
    if (said == null || said.on != ref.watch(todayDateProvider)) {
      return const SizedBox.shrink();
    }
    final problem = said.text;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Text(
          problem,
          key: const ValueKey<String>('fs-fuel-problem'),
          style: FsText.bodySmall.copyWith(color: FsColors.of(context).danger),
        ),
      ),
    );
  }

  Widget _waterCard(BuildContext context, FuelView view) {
    final colors = FsColors.of(context);
    final note = FsText.bodySmall.copyWith(color: colors.textMuted);
    final water = view.day.waterOz;
    final goal = view.goalOz;
    final draft = _typedOn == view.date ? _typed : null;
    final typed = draft?.round() ?? 0;
    final shownDraft = _draft;
    return FsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const FsSectionHead(title: 'Water'),
          const SizedBox(height: FsSectionSpacing.headToMeter),
          if (!view.durable) ...<Widget>[
            Text(
              notSavedNotice,
              style: FsText.bodySmall.copyWith(color: colors.danger),
            ),
            const SizedBox(height: 6),
          ],
          Semantics(
            key: const ValueKey<String>('fs-water-total'),
            container: true,
            label: goal == null
                ? 'Water today: $water ounces'
                : 'Water today: $water of $goal ounces'
                      '${view.goalMet ? '. Goal met' : ''}',
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    goal == null ? '$water oz' : '$water of $goal oz',
                    style: FsText.stat.copyWith(color: colors.text),
                  ),
                  if (goal != null) ...<Widget>[
                    const SizedBox(height: 6),
                    FsMeter(fraction: water / goal),
                  ],
                  if (view.goalMet) ...<Widget>[
                    const SizedBox(height: 6),
                    Text('Goal met', style: note),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              FsButton.ghost(
                key: const ValueKey<String>('fs-water-less'),
                label: '−$waterStepOz oz',
                semanticLabel: 'Take back $waterStepOz ounces',
                onPressed: water == 0
                    ? null
                    : () => _change(
                        water: true,
                        (fuel) => fuel.changeWater(
                          view.ownerId,
                          view.date,
                          -waterStepOz,
                        ),
                      ),
              ),
              FsButton(
                key: const ValueKey<String>('fs-water-more'),
                label: '+$waterStepOz oz',
                semanticLabel: 'Add $waterStepOz ounces',
                onPressed: water == maxWaterOz
                    ? null
                    : () => _change(
                        water: true,
                        (fuel) => fuel.changeWater(
                          view.ownerId,
                          view.date,
                          waterStepOz,
                        ),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              SizedBox(
                width: 110,
                child: FsNumberField(
                  key: ValueKey<String>(
                    'fs-water-amount-${view.date.iso}-$_added',
                  ),
                  value: draft,
                  onChanged: (double? value) => setState(() {
                    _typed = value;
                    _typedOn = view.date;
                    _draft++;
                  }),
                  semanticLabel: 'Ounces to add',
                  hint: 'oz',
                  max: maxWaterOz.toDouble(),
                ),
              ),
              FsButton.ghost(
                key: const ValueKey<String>('fs-water-add-amount'),
                label: 'Add',
                semanticLabel: 'Add this amount',
                onPressed: _saving || typed == 0 || water == maxWaterOz
                    ? null
                    : () => _change(
                        water: true,
                        draft: shownDraft,
                        (fuel) =>
                            fuel.changeWater(view.ownerId, view.date, typed),
                      ),
              ),
            ],
          ),
          _problemLine(context, water: true),
          if (goal == null) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              'You have not set a daily goal. Hydrate on Today checks itself '
              'once you set one and reach it.',
              style: note,
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: FsButton.ghost(
                key: const ValueKey<String>('fs-water-set-goal'),
                label: 'Set a goal in Settings',
                onPressed: widget.onSetGoal,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _fastingCard(BuildContext context, FuelView view) {
    final colors = FsColors.of(context);
    return FsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const FsSectionHead(title: 'Fasting'),
          const SizedBox(height: 4),
          MergeSemantics(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Fasting today',
                    style: FsText.body.copyWith(color: colors.text),
                  ),
                ),
                Switch(
                  key: const ValueKey<String>('fs-fasting-today'),
                  value: view.day.fasting,
                  activeThumbColor: colors.onAccent,
                  activeTrackColor: colors.accent,
                  onChanged: _saving
                      ? null
                      : (bool on) => _change(
                          water: false,
                          (fuel) =>
                              fuel.setFasting(view.ownerId, view.date, on),
                        ),
                ),
              ],
            ),
          ),
          _problemLine(context, water: false),
          Text(
            'Private. The app sends it nowhere, never scores it, and it '
            'checks no box on Today.',
            style: FsText.bodySmall.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _failedCard(BuildContext context) {
    return FsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Said to a screen reader when it happens, as a save that
          // failed is.
          Semantics(
            container: true,
            liveRegion: true,
            child: Text(
              'Fuel could not be read on this phone.',
              style: FsText.body.copyWith(color: FsColors.of(context).text),
            ),
          ),
          const SizedBox(height: 10),
          FsButton.ghost(
            key: const ValueKey<String>('fs-fuel-retry'),
            label: 'Try again',
            onPressed: () => ref.read(fuelViewModelProvider.notifier).retry(),
          ),
        ],
      ),
    );
  }
}
