import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../design/fs_button.dart';
import '../../../design/fs_card.dart';
import '../../../design/fs_checkbox_row.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_hero_header.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../../../app/active_store.dart';
import '../../session/application/session.dart';
import '../../session/application/session_actions.dart';
import '../application/terms_gate.dart';
import '../domain/terms.dart';

/// What the box beside "I agree" says, here and on the sign-in screen.
const String termsBoxLabel = "I'm 18 or older and I agree to the terms";

/// The first-launch terms page (FNS-005; S4a-Q1, choice A): before Today and
/// before every other screen, he ticks that he is 18 or older and agrees to
/// the terms. The app does not go past it until he does. The same page asks
/// again at the first start after a new version, signed in or not.
class TermsPage extends ConsumerStatefulWidget {
  const TermsPage({super.key, required this.onAgreed});

  /// Called once his agreement is kept: the app opens.
  final VoidCallback onAgreed;

  @override
  ConsumerState<TermsPage> createState() => _TermsPageState();
}

class _TermsPageState extends ConsumerState<TermsPage> {
  bool _ticked = false;
  bool _saving = false;
  bool _failed = false;
  String? _problem;

  Future<void> _agree() async {
    if (!_ticked || _saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    var kept = true;
    String? problem;
    try {
      await ref.read(sessionActionsProvider).agreeToCurrentTerms();
    } on SessionFailure catch (failure) {
      kept = false;
      problem = sessionProblemText(failure.problem);
    } catch (_) {
      kept = false;
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _failed = !kept;
      _problem = problem;
    });
    if (kept) widget.onAgreed();
  }

  Future<void> _signOut() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(sessionActionsProvider).signOut();
    } catch (_) {
      // Still signed in: the page stays, and he can try again.
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final account = ref.watch(accountAgreementProvider);
    final phone = ref.watch(phoneAgreementProvider);
    // The phone holds an agreement to this version, but nothing shows that
    // the account signed in agreed: the page asks for his own.
    final forAccount =
        account.asksForTerms &&
        phone != null &&
        phone.covers(ref.watch(termsVersionProvider));
    final updated = phone != null && !forAccount;
    // He agreed again and was refused again: nothing here settles it, so the
    // page offers only to sign out (K72, choice A).
    final refusedAgain = account.state == AccountAgreementState.refusedAgain;
    final refused =
        refusedAgain ||
        (account.state == AccountAgreementState.refused && !_failed);
    // Signed in, with his own file not open and ready (no file could be
    // opened at start, or his would not open): agreeing would need that
    // file, so he can always leave his account here and agree for the phone
    // signed out. Nothing of his file is shown or opened for it (H4).
    final session = ref.watch(currentSessionProvider);
    final ownFileOut =
        session is SignedIn &&
        !(ref.watch(activeStoreProvider).ownerId == session.uid &&
            ref.watch(storeStatusProvider) == StoreStatus.ready);
    final body = FsText.body.copyWith(color: colors.text);
    final note = FsText.bodySmall.copyWith(color: colors.textMuted);

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            FsHeroHeader(
              kicker: 'Forged & Sent',
              title: forAccount
                  ? 'Agree for your account'
                  : updated
                  ? 'We updated our terms'
                  : 'Before you begin',
            ),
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
                      forAccount
                          ? 'Your account has no agreement from you on this '
                                'phone yet. Agree once to keep going.'
                          : updated
                          ? 'Read what changed, then agree once to keep going.'
                          : 'Agree once, and the app opens. You are asked '
                                'again only when the terms change.',
                      style: body,
                    ),
                    const SizedBox(height: FsSpacing.block),
                    const FsSectionHead(title: 'The terms'),
                    const SizedBox(height: 4),
                    Text(termsPlaceholder, style: note),
                    const SizedBox(height: FsSpacing.block),
                    if (!refusedAgain) ...<Widget>[
                      FsCheckboxRow(
                        key: const ValueKey<String>('fs-terms-box'),
                        value: _ticked,
                        enabled: !_saving,
                        label: termsBoxLabel,
                        onChanged: (bool value) =>
                            setState(() => _ticked = value),
                      ),
                      const SizedBox(height: 12),
                      FsButton(
                        key: const ValueKey<String>('fs-terms-agree'),
                        label: 'I agree',
                        onPressed: _ticked && !_saving ? _agree : null,
                      ),
                    ],
                    if (account.asksForTerms || ownFileOut) ...<Widget>[
                      // His account's record is asked for here; if the
                      // server will not take it, he can still leave his
                      // account and use the phone signed out.
                      const SizedBox(height: 10),
                      FsButton.ghost(
                        key: const ValueKey<String>('fs-terms-sign-out'),
                        label: 'Sign out of this phone',
                        onPressed: _saving ? null : _signOut,
                      ),
                    ],
                    if (refused) ...<Widget>[
                      const SizedBox(height: 8),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          refusedAgain
                              ? 'The server refused the record of your '
                                    'agreement again. Sign out to use this '
                                    'phone without your account. What you '
                                    'saved in it stays on this phone.'
                              : 'The server refused the record of your '
                                    'agreement. Agree again to send it once '
                                    'more.',
                          key: const ValueKey<String>('fs-terms-refused'),
                          style: FsText.bodySmall.copyWith(
                            color: colors.danger,
                          ),
                        ),
                      ),
                    ],
                    if (_failed && !refusedAgain) ...<Widget>[
                      const SizedBox(height: 8),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _problem ?? 'That did not save. Try again.',
                          style: FsText.bodySmall.copyWith(
                            color: colors.danger,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
