import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  /// Counts the amounts added from the box: a new box, empty, after each.
  int _added = 0;

  /// Changes on their way to the store. Taps on "+8" and "-8" are all
  /// taken, one after the other; the box and the switch wait their turn.
  int _pending = 0;
  bool get _saving => _pending > 0;

  /// What went wrong, and on which card, or null. It stays until a change
  /// made after it is saved.
  ({bool water, String text})? _problem;

  Future<void> _change(
    Future<FuelChange> Function(FuelViewModel fuel) change, {
    required bool water,
    int? typed,
  }) async {
    // The amount in the box is added once, however fast he taps "Add".
    if (typed != null && _saving) return;
    // What this tap may clear: not a failure of one still on its way.
    final before = _problem;
    setState(() => _pending++);
    final result = await change(ref.read(fuelViewModelProvider.notifier));
    if (!mounted) return;
    setState(() {
      _pending--;
      switch (result) {
        case FuelChange.saved:
          if (identical(_problem, before)) _problem = null;
        case FuelChange.newDay:
          _problem = (water: water, text: fuelNewDayNotice);
        case FuelChange.failed:
          _problem = (water: water, text: fuelNotSavedNotice);
      }
      // Only what was added is cleared, not what he has typed since.
      if (result == FuelChange.saved && typed != null) {
        if (_typed?.round() == typed) {
          _typed = null;
          _added++;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fuelViewModelProvider);
    // While a change is on its way the last view stays on screen, but never
    // into the next day: his water yesterday is not today's.
    final last = state.value;
    final view = last?.date == ref.watch(todayDateProvider) ? last : null;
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
    final problem = _problem;
    if (problem == null || problem.water != water) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Text(
          problem.text,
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
                        (fuel) => fuel.changeWater(view.date, -waterStepOz),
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
                        (fuel) => fuel.changeWater(view.date, waterStepOz),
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
                        typed: typed,
                        (fuel) => fuel.changeWater(view.date, typed),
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
                          (fuel) => fuel.setFasting(view.date, on),
                        ),
                ),
              ],
            ),
          ),
          _problemLine(context, water: false),
          Text(
            'Private. It stays on this phone, is never scored and checks no '
            'box on Today.',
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
          Text(
            'Fuel could not be read on this phone.',
            style: FsText.body.copyWith(color: FsColors.of(context).text),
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
