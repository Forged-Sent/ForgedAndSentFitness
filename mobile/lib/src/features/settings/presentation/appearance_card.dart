import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_card.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_typography.dart';
import '../domain/appearance.dart';

/// His choice as the store holds it.
final appearanceProvider = StreamProvider<Appearance>(
  (ref) => ref.watch(localStoreProvider).settings.watchAppearance(),
  retry: (retryCount, error) => null,
);

/// What the app was started with, read from the store before the first
/// frame, so it never opens in the other look for a moment. `main` supplies
/// it.
final startAppearanceProvider = Provider<Appearance>((ref) => Appearance.phone);

/// The look the app is in: his choice as the store holds it. Until the store
/// has answered, or if it cannot be read, it is the choice last saved since
/// the app was opened. With none, it is what the app was started with while
/// the store has not answered, and the phone's if it cannot be read.
final shownAppearanceProvider = Provider<Appearance>((ref) {
  final stored = ref.watch(appearanceProvider);
  if (stored.hasValue && !stored.hasError) return stored.requireValue;
  final saved = ref.watch(appearanceSaveProvider.select((s) => s.saved));
  if (saved != null) return saved;
  return stored.hasError
      ? Appearance.phone
      : ref.watch(startAppearanceProvider);
});

/// Where the saving of his choice stands: the choice last saved since the
/// app was opened, and, after a save that failed, the number of that failure.
typedef AppearanceSaving = ({Appearance? saved, int? failure});

/// The saving of his choice. It outlives the Settings page: a choice still
/// being saved when he leaves keeps its place before the next one, and its
/// failure is told when he is back. A choice that is saved after one that
/// failed is what he asked for last, so nothing is left to tell.
final appearanceSaveProvider =
    NotifierProvider<AppearanceSave, AppearanceSaving>(AppearanceSave.new);

class AppearanceSave extends Notifier<AppearanceSaving> {
  /// The choice being stored now, and the one after it. While one is being
  /// saved the last tap waits, so what he tapped last is what he gets.
  Appearance? _now;
  Appearance? _next;

  int _failures = 0;

  @override
  AppearanceSaving build() => (saved: null, failure: null);

  Future<void> choose(Appearance appearance) async {
    if (_now != null) {
      // The choice on its way already needs no second save.
      _next = appearance == _now ? null : appearance;
      return;
    }
    // The notice goes while he tries again, so a screen reader says it
    // again if it comes back.
    state = (saved: state.saved, failure: null);
    final settings = ref.read(localStoreProvider).settings;
    var failed = false;
    _now = appearance;
    while (_now != null) {
      try {
        final saving = _now!;
        await settings.setAppearance(saving);
        failed = false;
        if (ref.mounted) state = (saved: saving, failure: null);
      } catch (_) {
        failed = true;
      }
      _now = _next;
      _next = null;
    }
    if (failed && ref.mounted) {
      state = (saved: state.saved, failure: ++_failures);
    }
  }
}

/// What the card says under the choices where the store keeps nothing, as
/// in the web preview: the choice holds until the app is closed.
const String appearanceNotKept = 'Kept until the app is closed.';

/// Settings' "Appearance" card: dark, light, or as the phone is set. The
/// app changes when the store has the choice.
class AppearanceCard extends ConsumerWidget {
  const AppearanceCard({super.key});

  static const Map<Appearance, String> _labels = <Appearance, String>{
    Appearance.dark: 'Dark',
    Appearance.light: 'Light',
    Appearance.phone: 'Follow the phone',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = FsColors.of(context);
    final chosen = ref.watch(shownAppearanceProvider);
    final failure = ref.watch(appearanceSaveProvider).failure;
    final kept = ref.watch(localStoreProvider).settings.durable;
    return FsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const FsSectionHead(title: 'Appearance'),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final MapEntry(key: value, value: label) in _labels.entries)
                FsButton.mini(
                  key: ValueKey<String>('fs-appearance-${value.name}'),
                  label: label,
                  selected: value == chosen,
                  onPressed: () =>
                      ref.read(appearanceSaveProvider.notifier).choose(value),
                ),
            ],
          ),
          if (failure != null) ...<Widget>[
            const SizedBox(height: 8),
            // A new one for each failure, so it is said again also when the
            // next try fails before a frame without it is drawn.
            Semantics(
              key: ValueKey<String>('fs-appearance-failure-$failure'),
              container: true,
              liveRegion: true,
              child: Text(
                'That did not save. Try again.',
                key: const ValueKey<String>('fs-appearance-not-saved'),
                style: FsText.bodySmall.copyWith(color: colors.danger),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            kept ? 'Kept on this phone.' : appearanceNotKept,
            style: FsText.bodySmall.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}
