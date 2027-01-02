import 'package:flutter/material.dart';

import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_typography.dart';

/// The search page owns both filters and its query. Dismissing a choice
/// without selecting an option must leave all three alone.
class ChallengeFilters extends StatefulWidget {
  const ChallengeFilters({
    super.key,
    required this.type,
    required this.gear,
    required this.equipment,
    required this.onChanged,
  });

  final String? type;
  final String? gear;
  final List<String> equipment;
  final void Function(String? type, String? gear) onChanged;

  @override
  State<ChallengeFilters> createState() => _ChallengeFiltersState();
}

// A null dialog result is Cancel. A choice with a null label clears a filter.
typedef _Choice = ({String? label});

class _ChallengeFiltersState extends State<ChallengeFilters> {
  bool _open = false;

  Future<void> _pick({required bool type}) async {
    if (!mounted || _open || ModalRoute.of(context)?.isCurrent != true) return;
    final current = type ? widget.type : widget.gear;
    final options = type
        ? const ['Family', 'Iron', 'Endure']
        : widget.equipment;
    _open = true;
    FocusScope.of(context).unfocus();
    final active = GlobalKey();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = active.currentContext;
      if (target != null && ModalRoute.of(target)?.isCurrent == true) {
        Scrollable.ensureVisible(target, alignment: 0.5);
      }
    });
    try {
      final choice = await showDialog<_Choice>(
        context: context,
        builder: (_) => _Picker(
          title: type ? 'Challenge type' : 'Listed equipment',
          all: type ? 'All types' : 'All equipment',
          selected: current,
          active: active,
          options: options,
        ),
      );
      if (!mounted ||
          choice == null ||
          ModalRoute.of(context)?.isCurrent != true)
        return;
      if (choice.label == current) return;
      widget.onChanged(
        type ? choice.label : widget.type,
        type ? widget.gear : choice.label,
      );
    } finally {
      _open = false;
    }
  }

  void _reset() {
    if (!mounted || _open || ModalRoute.of(context)?.isCurrent != true) return;
    widget.onChanged(null, null);
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    final gear = widget.gear;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FsButton.mini(
            key: const ValueKey('fs-guide-type'),
            label: type ?? 'Type',
            semanticLabel: 'Filter by challenge type, ${type ?? 'all types'}',
            selected: type != null,
            onPressed: () => _pick(type: true),
          ),
          FsButton.mini(
            key: const ValueKey('fs-guide-equipment'),
            label: gear ?? 'Equipment',
            semanticLabel:
                'Filter by listed equipment, ${gear ?? 'all equipment'}',
            selected: gear != null,
            onPressed: () => _pick(type: false),
          ),
          if (type != null || gear != null)
            FsButton.mini(
              key: const ValueKey('fs-guide-reset'),
              label: 'Reset filters',
              onPressed: _reset,
            ),
        ],
      ),
    );
  }
}

class _Picker extends StatelessWidget {
  const _Picker({
    required this.title,
    required this.all,
    required this.options,
    required this.selected,
    required this.active,
  });

  final String title;
  final String all;
  final List<String> options;
  final String? selected;
  final GlobalKey active;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return Dialog(
      backgroundColor: colors.background,
      insetPadding: const EdgeInsets.all(8),
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: title,
        child: FocusTraversalGroup(
          policy: WidgetOrderTraversalPolicy(
            requestFocusCallback:
                (node, {alignment, alignmentPolicy, duration, curve}) {
                  node.requestFocus();
                  final target = node.context;
                  if (target != null)
                    Scrollable.ensureVisible(target, alignment: 0.5);
                },
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                // Build every option so keyboard focus can land on the current
                // selection even at the bottom of the list.
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        child: Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: FsText.sectionTitle.copyWith(
                              color: colors.text,
                            ),
                          ),
                        ),
                      ),
                      for (final value in <String?>[null, ...options])
                        ListTile(
                          key: value == selected ? active : null,
                          autofocus: value == selected,
                          selected: value == selected,
                          selectedColor: colors.highlight,
                          title: Text(
                            value ?? all,
                            style: FsText.body.copyWith(
                              color: value == selected
                                  ? colors.highlight
                                  : colors.text,
                            ),
                          ),
                          trailing: value == selected
                              ? const Icon(Icons.check)
                              : null,
                          onTap: () {
                            if (context.mounted &&
                                ModalRoute.of(context)?.isCurrent == true)
                              Navigator.of(
                                context,
                              ).pop<_Choice>((label: value));
                          },
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: FsButton.ghost(
                  onPressed: () {
                    if (context.mounted &&
                        ModalRoute.of(context)?.isCurrent == true)
                      Navigator.of(context).pop();
                  },
                  label: 'Cancel',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
