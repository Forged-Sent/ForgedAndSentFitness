import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_typography.dart';
import '../domain/help_catalog.dart';
import '../domain/help_topic.dart';

/// Browse titles only. A selection opens one answer in the existing
/// search page. Only that page can take the reader to another screen.
Future<HelpTopic?> browseHelpTopics(BuildContext context) =>
    showDialog<HelpTopic>(context: context, builder: (_) => const _Topics());

class _Topics extends StatefulWidget {
  const _Topics();

  @override
  State<_Topics> createState() => _TopicsState();
}

class _TopicsState extends State<_Topics> {
  bool _done = false;

  void _finish([HelpTopic? topic]) {
    if (_done || !mounted || ModalRoute.isCurrentOf(context) != true) return;
    _done = true;
    Navigator.of(context).pop(topic);
  }

  String _section(HelpTopic topic) => switch (topic.destination) {
    HelpDestination.today || HelpDestination.devotional => 'Today',
    HelpDestination.journal || HelpDestination.newJournalEntry => 'Journal',
    HelpDestination.train => 'Train',
    HelpDestination.settings => 'Settings',
  };

  late final _groups = _grouped();

  Map<String, List<HelpTopic>> _grouped() {
    final groups = <String, List<HelpTopic>>{};
    for (final entry in helpTopics) {
      (groups[_section(entry)] ??= []).add(entry);
    }
    for (final entries in groups.values) {
      entries.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _finish},
      child: Focus(
        autofocus: true,
        skipTraversal: true,
        child: Dialog(
          insetPadding: const EdgeInsets.all(12),
          backgroundColor: colors.background,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Semantics(
              scopesRoute: true,
              namesRoute: true,
              explicitChildNodes: true,
              label: 'Browse topics',
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final section in [
                      'Today',
                      'Train',
                      'Journal',
                      'Settings',
                    ])
                      if (_groups[section] case final topics?) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                          child: Semantics(
                            header: true,
                            child: Text(
                              section,
                              style: FsText.sectionTitle.copyWith(
                                color: colors.highlight,
                              ),
                            ),
                          ),
                        ),
                        for (final topic in topics)
                          ListTile(
                            key: ValueKey('fs-topic-name-${topic.id}'),
                            minTileHeight: 48,
                            title: Text(
                              topic.title,
                              style: FsText.body.copyWith(color: colors.text),
                            ),
                            onTap: () => _finish(topic),
                          ),
                      ],
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: FsButton.ghost(
                        label: 'Cancel',
                        onPressed: _finish,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
