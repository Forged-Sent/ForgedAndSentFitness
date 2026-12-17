import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../design/fs_button.dart';
import '../../../design/fs_card.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_hero_header.dart';
import '../../../design/fs_page_bar.dart';
import '../../../design/fs_text_field.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../application/session.dart';
import '../application/session_actions.dart';
import '../domain/password_rules.dart';

/// What "Forgot password" says, whether or not an account has the address:
/// the app never tells which addresses have one.
const String resetSentNotice =
    'If an account has that address, a link to choose a new password is on '
    'its way to it.';

/// Email sign-in: his address and password, "Forgot password", and the way
/// to make an account. Reached from the sign-in screen with the terms box
/// ticked.
class EmailSignInPage extends ConsumerStatefulWidget {
  const EmailSignInPage({
    super.key,
    required this.onBack,
    required this.onSignedIn,
    required this.onCreateAccount,
  });

  final VoidCallback onBack;
  final VoidCallback onSignedIn;
  final VoidCallback onCreateAccount;

  @override
  ConsumerState<EmailSignInPage> createState() => _EmailSignInPageState();
}

class _EmailSignInPageState extends ConsumerState<EmailSignInPage> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  bool _busy = false;
  String? _problem;
  String? _notice;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
      _notice = null;
    });
    try {
      await work();
    } on SessionFailure catch (failure) {
      if (mounted)
        setState(() => _problem = sessionProblemText(failure.problem));
    } catch (_) {
      if (mounted) {
        setState(() => _problem = sessionProblemText(SessionProblem.unknown));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _signIn() => _run(() async {
    await ref
        .read(sessionActionsProvider)
        .signIn(
          (sessions) => sessions.signInWithEmail(_email.text, _password.text),
        );
    if (mounted) widget.onSignedIn();
  });

  Future<void> _forgot() => _run(() async {
    if (_email.text.trim().isEmpty) {
      setState(() => _problem = 'Type your email address first.');
      return;
    }
    await ref.read(sessionRepositoryProvider).sendPasswordReset(_email.text);
    if (mounted) setState(() => _notice = resetSentNotice);
  });

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return _EmailPageFrame(
      onBack: widget.onBack,
      title: 'Sign in with email',
      children: <Widget>[
        FsTextField(
          key: const ValueKey<String>('fs-email'),
          controller: _email,
          label: 'Email',
          keyboardType: TextInputType.emailAddress,
          autofillHints: const <String>[AutofillHints.email],
          enabled: !_busy,
        ),
        const SizedBox(height: 14),
        FsPasswordField(
          key: const ValueKey<String>('fs-password'),
          controller: _password,
          enabled: !_busy,
          onSubmitted: (_) => _signIn(),
        ),
        const SizedBox(height: 16),
        FsButton(
          key: const ValueKey<String>('fs-email-sign-in'),
          label: 'Sign in',
          onPressed: _busy ? null : _signIn,
        ),
        const SizedBox(height: 10),
        FsButton.ghost(
          key: const ValueKey<String>('fs-forgot-password'),
          label: 'Forgot password',
          onPressed: _busy ? null : _forgot,
        ),
        const SizedBox(height: 10),
        FsButton.ghost(
          key: const ValueKey<String>('fs-open-create-account'),
          label: 'Create an account',
          onPressed: _busy ? null : widget.onCreateAccount,
        ),
        const SizedBox(height: 10),
        Text(
          'After several wrong tries, sign-in is paused for a while.',
          style: FsText.bodySmall.copyWith(color: colors.textMuted),
        ),
        _Message(problem: _problem, notice: _notice, colors: colors),
      ],
    );
  }
}

/// Create an account with an email address and a password. The address is
/// sent a link that verifies it; nothing in S4a waits for him to follow it.
class CreateAccountPage extends ConsumerStatefulWidget {
  const CreateAccountPage({
    super.key,
    required this.onBack,
    required this.onSignedIn,
  });

  final VoidCallback onBack;
  final VoidCallback onSignedIn;

  @override
  ConsumerState<CreateAccountPage> createState() => _CreateAccountPageState();
}

class _CreateAccountPageState extends ConsumerState<CreateAccountPage> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  bool _busy = false;
  String? _nameProblem;
  String? _passwordProblem;
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_busy) return;
    final noName = _name.text.trim().isEmpty ? 'Give your name.' : null;
    final weak = newPasswordProblem(_password.text);
    setState(() {
      _nameProblem = noName;
      _passwordProblem = weak;
      _problem = null;
    });
    if (noName != null || weak != null) return;
    setState(() => _busy = true);
    String? problem;
    var done = false;
    try {
      await ref
          .read(sessionActionsProvider)
          .signIn(
            (sessions) =>
                sessions.createAccount(_email.text, _password.text, _name.text),
          );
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
    return _EmailPageFrame(
      onBack: widget.onBack,
      title: 'Create an account',
      children: <Widget>[
        FsTextField(
          key: const ValueKey<String>('fs-new-name'),
          controller: _name,
          label: 'Name',
          errorText: _nameProblem,
          autofillHints: const <String>[AutofillHints.name],
          maxLength: 80,
          enabled: !_busy,
        ),
        const SizedBox(height: 14),
        FsTextField(
          key: const ValueKey<String>('fs-new-email'),
          controller: _email,
          label: 'Email',
          keyboardType: TextInputType.emailAddress,
          autofillHints: const <String>[AutofillHints.email],
          enabled: !_busy,
        ),
        const SizedBox(height: 14),
        FsPasswordField(
          key: const ValueKey<String>('fs-new-password'),
          controller: _password,
          newPassword: true,
          errorText: _passwordProblem,
          enabled: !_busy,
          onSubmitted: (_) => _create(),
        ),
        const SizedBox(height: 6),
        Text(
          'At least $minimumPasswordLength characters, and not one of the '
          'most common passwords. A link to confirm your address is sent to '
          'it.',
          style: FsText.bodySmall.copyWith(color: colors.textMuted),
        ),
        const SizedBox(height: 16),
        FsButton(
          key: const ValueKey<String>('fs-create-account'),
          label: 'Create account',
          onPressed: _busy ? null : _create,
        ),
        _Message(problem: _problem, notice: null, colors: colors),
      ],
    );
  }
}

class _EmailPageFrame extends StatelessWidget {
  const _EmailPageFrame({
    required this.onBack,
    required this.title,
    required this.children,
  });

  final VoidCallback onBack;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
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
          child: FsPageBar(onBack: onBack),
        ),
        FsHeroHeader(kicker: 'Your account', title: title),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            FsSpacing.page,
            FsSpacing.block,
            FsSpacing.page,
            FsSpacing.pageBottom,
          ),
          child: FsCard(
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.problem,
    required this.notice,
    required this.colors,
  });

  final String? problem;
  final String? notice;
  final FsColors colors;

  @override
  Widget build(BuildContext context) {
    final text = problem ?? notice;
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Semantics(
        liveRegion: true,
        child: Text(
          text,
          style: FsText.bodySmall.copyWith(
            color: problem != null ? colors.danger : colors.textMuted,
          ),
        ),
      ),
    );
  }
}
