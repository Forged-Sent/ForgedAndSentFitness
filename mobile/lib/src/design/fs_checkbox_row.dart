import 'package:flutter/material.dart';

import 'fs_colors.dart';
import 'fs_tokens.dart';
import 'fs_typography.dart';

/// A checkbox on its own, with what it says beside it: the prototype's
/// `label.lg-agree` and its `input[type=checkbox]`.
///
/// The whole row is one target, at least 48 points tall, and a screen
/// reader reads it as one checkbox named by [label], checked or not.
/// Unlike Today's box rows ([FsBoxRow]) nothing is recorded by ticking it:
/// it is a field of the screen it is on.
class FsCheckboxRow extends StatelessWidget {
  const FsCheckboxRow({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.enabled = true,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  /// What ticking it says, for example "I'm 18 or older and I agree to
  /// the terms".
  final String label;

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return MergeSemantics(
      child: Semantics(
        checked: value,
        enabled: enabled,
        child: InkWell(
          borderRadius: BorderRadius.circular(FsRadius.base),
          onTap: enabled ? () => onChanged(!value) : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Checkbox(
                  value: value,
                  onChanged: enabled
                      ? (bool? next) => onChanged(next ?? false)
                      : null,
                  activeColor: colors.accent,
                  checkColor: colors.onAccent,
                  side: BorderSide(color: colors.textMuted, width: 1.5),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      label,
                      style: FsText.body.copyWith(color: colors.text),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
