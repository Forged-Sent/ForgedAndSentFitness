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

/// Settings' "Appearance" card: dark, light, or as the phone is set. The
/// app changes when the store has the choice.
class AppearanceCard extends ConsumerStatefulWidget {
  const AppearanceCard({super.key});

  @override
  ConsumerState<AppearanceCard> createState() => _AppearanceCardState();
}

class _AppearanceCardState extends ConsumerState<AppearanceCard> {
  bool _saving = false;
  bool _failed = false;

  static const Map<Appearance, String> _labels = <Appearance, String>{
    Appearance.dark: 'Dark',
    Appearance.light: 'Light',
    Appearance.phone: 'Follow the phone',
  };

  Future<void> _choose(Appearance appearance) async {
    if (_saving) return;
    setState(() => _saving = true);
    var saved = true;
    try {
      await ref.read(localStoreProvider).settings.setAppearance(appearance);
    } catch (_) {
      saved = false;
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _failed = !saved;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final Appearance chosen =
        ref.watch(appearanceProvider).value ??
        ref.watch(startAppearanceProvider);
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
                  onPressed: () => _choose(value),
                ),
            ],
          ),
          if (_failed) ...<Widget>[
            const SizedBox(height: 8),
            Semantics(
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
            'Kept on this phone.',
            style: FsText.bodySmall.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}
