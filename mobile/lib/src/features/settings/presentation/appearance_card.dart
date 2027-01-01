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
final appearanceProvider = StreamProvider.autoDispose
    .family<Appearance, LocalStore>(
      (ref, store) => store.settings.watchAppearance(),
      retry: (retryCount, error) => null,
    );

/// What the app was started with, read from the store before the first
/// frame, so it never opens in the other look for a moment. `main` supplies
/// it.
final startAppearanceProvider = Provider<Appearance>((ref) => Appearance.phone);

/// The look the app is in, and the choice the card marks.
///
/// Only this app writes his choice, and only from here, so what he chose
/// since it was opened comes before anything the store answers, also an
/// answer that was on its way when he chose. Until he chooses it is the
/// stored one, and until that is read, or if it cannot be, what the app was
/// started with.
final shownAppearanceProvider = Provider<Appearance>((ref) {
  final store = ref.watch(localStoreProvider);
  final choice = appearanceChoiceProvider(store);
  return ref.watch(choice.select((value) => value.chosen)) ??
      ref.watch(appearanceProvider(store)).value ??
      ref.watch(startAppearanceProvider);
});

/// What he chose since the app was opened, null for nothing yet, and, after
/// a save that failed, the number of that failure.
typedef AppearanceChoice = ({Appearance? chosen, int? failure});

/// His choosing, and the saving of it. The app takes the look he taps at
/// once, and goes back to the last one that was saved if it cannot be kept.
/// It outlives the Settings page: a choice still being saved when he leaves
/// keeps its place before the next one, and its failure is told when he is
/// back. A choice that is saved after one that failed is what he asked for
/// last, so nothing is left to tell.
final appearanceChoiceProvider = NotifierProvider.autoDispose
    .family<AppearanceChooser, AppearanceChoice, LocalStore>(
      AppearanceChooser.new,
    );

class AppearanceChooser extends Notifier<AppearanceChoice> {
  AppearanceChooser(this._store);

  // The app watches this queue even with Settings closed. A different
  // local store gets its own queue, saved choice and failure notice.
  final LocalStore _store;

  /// The choice being stored now, and the one after it. While one is being
  /// saved the last tap waits, so what he tapped last is what he gets.
  Appearance? _now;
  Appearance? _next;

  /// The last choice that was saved since the app was opened.
  Appearance? _saved;

  int _failures = 0;

  /// A save failed with nothing saved to go back to, while the stored look
  /// was still being read. If that read fails too, it is asked for once more.
  bool _readAgainIfItFails = false;

  @override
  AppearanceChoice build() {
    ref.listen(appearanceProvider(_store), (_, read) {
      if (!_readAgainIfItFails || read.isLoading) return;
      _readAgainIfItFails = false;
      if (read.hasError) ref.invalidate(appearanceProvider(_store));
    });
    return (chosen: null, failure: null);
  }

  Future<void> choose(Appearance appearance) async {
    // The notice goes while he tries again, so a screen reader says it
    // again if it comes back.
    state = (chosen: appearance, failure: null);
    if (_now != null) {
      // The choice on its way already needs no second save.
      _next = appearance == _now ? null : appearance;
      return;
    }
    final settings = _store.settings;
    var failed = false;
    _now = appearance;
    while (_now != null) {
      try {
        await settings.setAppearance(_now!);
        _saved = _now;
        failed = false;
      } catch (_) {
        failed = true;
      }
      _now = _next;
      _next = null;
    }
    if (!failed ||
        !ref.mounted ||
        !identical(ref.read(localStoreProvider), _store)) {
      return;
    }
    state = (chosen: _saved, failure: ++_failures);
    // Nothing was saved to go back to. If what is stored could not be read
    // either, it is asked for once more.
    if (_saved != null) return;
    final read = ref.read(appearanceProvider(_store));
    if (read.isLoading) {
      _readAgainIfItFails = true;
    } else if (read.hasError) {
      ref.invalidate(appearanceProvider(_store));
    }
  }
}

/// What the card says under the choices where the store keeps nothing, as
/// in the web preview: the choice holds until the app is closed.
const String appearanceNotKept = 'Kept until the app is closed.';

/// Settings' "Appearance" card: dark, light, or as the phone is set.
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
    final store = ref.watch(localStoreProvider);
    final choice = appearanceChoiceProvider(store);
    final failure = ref.watch(choice).failure;
    final kept = store.settings.durable;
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
                  onPressed: () {
                    if (!context.mounted ||
                        !identical(ref.read(localStoreProvider), store)) {
                      return;
                    }
                    ref.read(choice.notifier).choose(value);
                  },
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
