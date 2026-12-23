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

/// The look the app is in: his choice, or what the app was started with
/// until the store has answered. If his choice cannot be read, the phone's.
final shownAppearanceProvider = Provider<Appearance>((ref) {
  final stored = ref.watch(appearanceProvider);
  if (stored.hasError) return Appearance.phone;
  return stored.value ?? ref.watch(startAppearanceProvider);
});

/// The saving of his choice; its state is null, or after a save that failed
/// the number of that failure. It outlives the Settings page: a choice still
/// being saved when he leaves keeps its place before the next one, and its
/// failure is told when he is back. A choice that is saved after one that
/// failed is what he asked for last, so nothing is left to tell.
final appearanceSaveProvider = NotifierProvider<AppearanceSave, int?>(
  AppearanceSave.new,
);

class AppearanceSave extends Notifier<int?> {
  /// The choice being stored now, and the one after it. While one is being
  /// saved the last tap waits, so what he tapped last is what he gets.
  Appearance? _now;
  Appearance? _next;

  int _failures = 0;

  @override
  int? build() => null;

  Future<void> choose(Appearance appearance) async {
    if (_now != null) {
      // The choice on its way already needs no second save.
      _next = appearance == _now ? null : appearance;
      return;
    }
    // The notice goes while he tries again, so a screen reader says it
    // again if it comes back.
    state = null;
    final settings = ref.read(localStoreProvider).settings;
    var saved = true;
    var anySaved = false;
    _now = appearance;
    while (_now != null) {
      try {
        await settings.setAppearance(_now!);
        saved = anySaved = true;
      } catch (_) {
        saved = false;
      }
      _now = _next;
      _next = null;
    }
    if (!ref.mounted) return;
    state = saved ? null : ++_failures;
    // A choice that could not be read before is read again now that one is
    // stored, or the app would not follow it until it is opened again.
    if (anySaved && ref.read(appearanceProvider).hasError) {
      ref.invalidate(appearanceProvider);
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
    final failure = ref.watch(appearanceSaveProvider);
    // The settings are kept where the day's boxes are: in one store.
    final kept = ref.watch(localStoreProvider).days.durable;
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
