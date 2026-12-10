import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../design/fs_button.dart';
import '../../../design/fs_card.dart';
import '../../../design/fs_checkbox_row.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_hero_header.dart';
import '../../../design/fs_page_bar.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../../terms/domain/terms.dart';
import '../../terms/presentation/terms_page.dart';
import '../application/session.dart';
import '../application/sign_in_flow.dart';

/// The sign-in screen (the approved sign-in design): the 18+ terms box, and
/// three ways in, Apple, Google, or email and password. None of the three
/// can be used until the box is ticked.
class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({
    super.key,
    required this.onBack,
    required this.onSignedIn,
    required this.onEmail,
  });

  final VoidCallback onBack;

  /// Called once he is signed in and his own file is open.
  final VoidCallback onSignedIn;

  /// Opens the email sign-in screen. Only reachable with the box ticked.
  final VoidCallback onEmail;

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  bool _ticked = false;
  bool _busy = false;
  String? _problem;

  Future<void> _signIn(SignInAttempt attempt) async {
    if (!_ticked || _busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    String? problem;
    var done = false;
    try {
      await signIn(ref, attempt);
      done = true;
    } on SessionFailure catch (failure) {
      problem = sessionProblemText(failure.problem);
    } catch (_) {
      problem = sessionProblemText(SessionProblem.unknown);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem;
    });
    if (done) widget.onSignedIn();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final note = FsText.bodySmall.copyWith(color: colors.textMuted);
    final ready = _ticked && !_busy;

    return ListView(
      padding: EdgeInsets.zero,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            FsSpacing.page,
            20,
            FsSpacing.page,
            2,
          ),
          child: FsPageBar(onBack: widget.onBack),
        ),
        const FsHeroHeader(kicker: 'Your account', title: 'Sign in'),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            FsSpacing.page,
            FsSpacing.block,
            FsSpacing.page,
            FsSpacing.pageBottom,
          ),
          child: FsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Sign in with Apple, Google, or your email address. You '
                  'stay signed in on this phone until you sign out.',
                  style: FsText.body.copyWith(color: colors.text),
                ),
                const SizedBox(height: 8),
                Text(termsPlaceholder, style: note),
                const SizedBox(height: 12),
                FsCheckboxRow(
                  key: const ValueKey<String>('fs-sign-in-terms-box'),
                  value: _ticked,
                  enabled: !_busy,
                  label: termsBoxLabel,
                  onChanged: (bool value) => setState(() => _ticked = value),
                ),
                const SizedBox(height: 12),
                FsButton(
                  key: const ValueKey<String>('fs-sign-in-apple'),
                  label: 'Continue with Apple',
                  onPressed: ready
                      ? () => _signIn((sessions) => sessions.signInWithApple())
                      : null,
                ),
                const SizedBox(height: 10),
                FsButton(
                  key: const ValueKey<String>('fs-sign-in-google'),
                  label: 'Continue with Google',
                  onPressed: ready
                      ? () => _signIn((sessions) => sessions.signInWithGoogle())
                      : null,
                ),
                const SizedBox(height: 10),
                FsButton.ghost(
                  key: const ValueKey<String>('fs-sign-in-email'),
                  label: 'Sign up or sign in with email',
                  onPressed: ready ? widget.onEmail : null,
                ),
                if (_problem != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _problem!,
                      style: FsText.bodySmall.copyWith(color: colors.danger),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
