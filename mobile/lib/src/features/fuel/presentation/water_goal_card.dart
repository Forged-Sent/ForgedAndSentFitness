import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_card.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_number_field.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_typography.dart';
import '../../today/presentation/today_page.dart' show notSavedNotice;
import '../domain/fuel_day.dart';
import 'fuel_page.dart' show fuelNotSavedNotice;
import 'fuel_view_model.dart';

/// Settings' "Water goal" card: he types his own daily goal. The app
/// suggests none (record `2026-12-05-fuel-water-goal`, choice A, open).
class WaterGoalCard extends ConsumerStatefulWidget {
  const WaterGoalCard({super.key});

  @override
  ConsumerState<WaterGoalCard> createState() => _WaterGoalCardState();
}

class _WaterGoalCardState extends ConsumerState<WaterGoalCard> {
  double? _typed;

  /// A new, empty box after each goal saved.
  int _stored = 0;

  /// The store the card last showed: another one is another man's, and what
  /// was typed for the first is not carried over.
  LocalStore? _store;

  /// Saves [goalOz] for the man whose card showed the button: [shown] is
  /// his store. A button kept from his card and pressed when another man's
  /// file is open saves nothing, and removes nothing.
  Future<void> _save(int? goalOz, LocalStore shown) async {
    if (!identical(shown, ref.read(localStoreProvider))) return;
    final typed = _typed;
    final store = _store;
    final saved = await ref.read(waterGoalSaveProvider.notifier).save(goalOz);
    // Only the goal that was saved is cleared from the box: not what he has
    // typed since, nor what stands there when he removes the old goal. Nor
    // what another man typed, were it the same number: the store is his.
    if (!mounted || !saved || goalOz == null || _typed != typed) return;
    if (!identical(store, _store)) return;
    setState(() {
      _typed = null;
      _stored++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final store = ref.watch(localStoreProvider);
    if (!identical(store, _store)) {
      _store = store;
      _typed = null;
      _stored++;
    }
    final goal = ref.watch(waterGoalProvider);
    // A goal kept from before a new reading may be another man's.
    final known = goal.hasValue && !goal.hasError && !goal.isLoading;
    final goalOz = known ? goal.value : null;
    final (:saving, :failed) = ref.watch(waterGoalSaveProvider);
    final typed = _typed?.round() ?? 0;
    return FsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const FsSectionHead(title: 'Water goal'),
          const SizedBox(height: 6),
          // A goal that cannot be read is said to a screen reader when
          // it happens.
          Semantics(
            container: true,
            liveRegion: goal.hasError,
            child: Text(
              goal.hasError
                  ? 'Your goal could not be read on this phone.'
                  : goal.isLoading
                  ? 'Loading…'
                  : goalOz == null
                  ? 'No daily goal set.'
                  : '$goalOz oz a day',
              key: const ValueKey<String>('fs-water-goal'),
              style: FsText.body.copyWith(color: colors.text),
            ),
          ),
          if (goal.hasError) ...<Widget>[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: FsButton.ghost(
                key: const ValueKey<String>('fs-water-goal-retry'),
                label: 'Try again',
                onPressed: () => ref.invalidate(waterGoalProvider),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              SizedBox(
                width: 110,
                child: FsNumberField(
                  key: ValueKey<String>('fs-water-goal-field-$_stored'),
                  value: _typed,
                  onChanged: (double? value) => setState(() => _typed = value),
                  semanticLabel: 'Daily water goal in ounces',
                  hint: 'oz',
                  max: maxWaterOz.toDouble(),
                ),
              ),
              FsButton.ghost(
                key: const ValueKey<String>('fs-water-goal-save'),
                label: 'Save goal',
                // Not while the goal he has is unknown: he would replace
                // it unseen.
                onPressed: saving || typed == 0 || !known
                    ? null
                    : () => _save(typed, store),
              ),
              if (goalOz != null)
                FsButton.ghost(
                  key: const ValueKey<String>('fs-water-goal-clear'),
                  label: 'Remove goal',
                  onPressed: saving || !known ? null : () => _save(null, store),
                ),
            ],
          ),
          if (failed) ...<Widget>[
            const SizedBox(height: 8),
            Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                fuelNotSavedNotice,
                key: const ValueKey<String>('fs-water-goal-not-saved'),
                style: FsText.bodySmall.copyWith(color: colors.danger),
              ),
            ),
          ],
          const SizedBox(height: 8),
          if (!store.days.durable) ...<Widget>[
            Text(
              notSavedNotice,
              style: FsText.bodySmall.copyWith(color: colors.danger),
            ),
            const SizedBox(height: 6),
          ],
          Text(
            'The number is yours: the app suggests none. Hydrate on Today '
            'checks itself when your water in Fuel reaches it. Private, and '
            'the app sends it nowhere.',
            style: FsText.bodySmall.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}
