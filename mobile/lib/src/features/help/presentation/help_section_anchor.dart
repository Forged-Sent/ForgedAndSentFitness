import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/help_topic.dart';

export '../domain/help_topic.dart' show HelpSection;

/// Keys scoped to the app container, with no retained navigation request.
final helpSectionKeysProvider = Provider<Map<HelpSection, GlobalKey>>(
  (_) => {for (final section in HelpSection.values) section: GlobalKey()},
);

/// Marks the visible control or heading for a Help answer.
class HelpSectionAnchor extends ConsumerWidget {
  const HelpSectionAnchor({
    super.key,
    required this.section,
    required this.child,
  });

  final HelpSection section;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => KeyedSubtree(
    key: ref.watch(helpSectionKeysProvider)[section],
    child: child,
  );
}
