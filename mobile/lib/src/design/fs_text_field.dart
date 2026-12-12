import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'fs_colors.dart';
import 'fs_tokens.dart';
import 'fs_typography.dart';

/// A box for one line of text, with its name above it: the prototype's
/// `input.field`.
///
/// The name is drawn above the box, not inside it, so it stays on screen
/// while he types, and a screen reader says it once, as the box's name.
/// [errorText], when given, is drawn under the box in the danger color and
/// the box is outlined in it.
class FsTextField extends StatelessWidget {
  const FsTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.errorText,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.next,
    this.autofillHints,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.focusNode,
    this.maxLength = 254,
  });

  final TextEditingController controller;

  /// The box's name, above it and for a screen reader: "Email".
  final String label;

  /// Shown, muted, while the box is empty.
  final String? hint;

  /// What is wrong with what he typed, under the box. Null when nothing is.
  final String? errorText;

  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;
  final FocusNode? focusNode;

  /// The most characters the box takes. 254 is the longest email address.
  final int maxLength;

  @override
  Widget build(BuildContext context) {
    return _FsFieldFrame(
      label: label,
      errorText: errorText,
      field: (InputDecoration decoration, TextStyle style, Color cursor) =>
          TextField(
            controller: controller,
            focusNode: focusNode,
            enabled: enabled,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            autofillHints: autofillHints,
            autocorrect: false,
            maxLines: 1,
            inputFormatters: <TextInputFormatter>[
              LengthLimitingTextInputFormatter(maxLength),
            ],
            style: style,
            cursorColor: cursor,
            decoration: decoration.copyWith(hintText: hint),
          ),
    );
  }
}

/// A box for a password: what he types is hidden unless he asks to see it.
///
/// The keyboard is asked not to suggest, correct or learn from it. The
/// button at the end of the box shows or hides what is typed; a screen
/// reader calls it "Show password" or "Hide password".
class FsPasswordField extends StatefulWidget {
  const FsPasswordField({
    super.key,
    required this.controller,
    this.label = 'Password',
    this.errorText,
    this.newPassword = false,
    this.textInputAction = TextInputAction.done,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.focusNode,
  });

  final TextEditingController controller;
  final String label;
  final String? errorText;

  /// True on a screen that makes a password, so that the phone's password
  /// manager offers to make and save one; false where he signs in.
  final bool newPassword;

  final TextInputAction textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;
  final FocusNode? focusNode;

  @override
  State<FsPasswordField> createState() => _FsPasswordFieldState();
}

class _FsPasswordFieldState extends State<FsPasswordField> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return _FsFieldFrame(
      label: widget.label,
      errorText: widget.errorText,
      field: (InputDecoration decoration, TextStyle style, Color cursor) =>
          TextField(
            controller: widget.controller,
            focusNode: widget.focusNode,
            enabled: widget.enabled,
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
            obscureText: !_shown,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            keyboardType: TextInputType.visiblePassword,
            textInputAction: widget.textInputAction,
            autofillHints: <String>[
              widget.newPassword
                  ? AutofillHints.newPassword
                  : AutofillHints.password,
            ],
            maxLines: 1,
            inputFormatters: <TextInputFormatter>[
              LengthLimitingTextInputFormatter(128),
            ],
            style: style,
            cursorColor: cursor,
            decoration: decoration.copyWith(
              suffixIcon: IconButton(
                tooltip: _shown ? 'Hide password' : 'Show password',
                onPressed: widget.enabled
                    ? () => setState(() => _shown = !_shown)
                    : null,
                icon: Icon(
                  _shown ? Icons.visibility_off : Icons.visibility,
                  color: colors.textMuted,
                ),
              ),
            ),
          ),
    );
  }
}

/// The name above, the box, and what is wrong under it: shared by the
/// one-line boxes so that they look and read alike.
class _FsFieldFrame extends StatelessWidget {
  const _FsFieldFrame({
    required this.label,
    required this.errorText,
    required this.field,
  });

  final String label;
  final String? errorText;
  final Widget Function(InputDecoration, TextStyle, Color) field;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final invalid = errorText != null;
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(FsRadius.base),
      borderSide: BorderSide(color: color, width: width),
    );
    final resting = invalid
        ? border(colors.danger, 2)
        : border(colors.hairline, 1);
    final decoration = InputDecoration(
      isDense: true,
      filled: true,
      fillColor: colors.background,
      hintStyle: FsText.body.copyWith(color: colors.textMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: resting,
      enabledBorder: resting,
      disabledBorder: border(colors.hairline, 1),
      focusedBorder: border(invalid ? colors.danger : colors.accent, 2),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              label,
              style: FsText.bodySmall.copyWith(
                color: colors.text,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        Semantics(
          label: label,
          child: field(
            decoration,
            FsText.body.copyWith(color: colors.text),
            colors.accent,
          ),
        ),
        if (invalid)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Semantics(
              liveRegion: true,
              child: Text(
                errorText!,
                style: FsText.bodySmall.copyWith(color: colors.danger),
              ),
            ),
          ),
      ],
    );
  }
}
