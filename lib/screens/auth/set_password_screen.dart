import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/inputs.dart';

/// Where a mailed link lands: the account exists, has no password, and is
/// waiting for its owner to choose one.
///
/// Serves both entry points — a first-time invite and a "forgot password"
/// reset — because they are the same operation on the same kind of session.
/// Only the wording differs, driven by [AppState.spIsInvite].
///
/// Deliberately has no back affordance. Arriving here means a link was opened,
/// so there is no previous screen; and the session this screen holds is the
/// only thing that can set a password on the account. Leaving without setting
/// one would strand the user until another link was issued, so the only way
/// out is forward. `setPw` is in [AppState.rootScreens], which is what keeps
/// the system back button from finding anything to pop.
class SetPasswordScreen extends StatefulWidget {
  const SetPasswordScreen({super.key, required this.state});
  final AppState state;

  @override
  State<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends State<SetPasswordScreen> {
  late final TextEditingController _pw;
  late final TextEditingController _confirm;

  @override
  void initState() {
    super.initState();
    _pw = TextEditingController(text: widget.state.spPw);
    _confirm = TextEditingController(text: widget.state.spConfirm);
  }

  @override
  void didUpdateWidget(covariant SetPasswordScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The state clears both fields after a successful save and when a second
    // link arrives; without this the controllers would keep the old text.
    if (_pw.text != widget.state.spPw) _pw.text = widget.state.spPw;
    if (_confirm.text != widget.state.spConfirm) {
      _confirm.text = widget.state.spConfirm;
    }
  }

  @override
  void dispose() {
    _pw.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final isInvite = s.spIsInvite;

    return Container(
      color: Colors.white,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              Text(
                isInvite ? 'Create your password' : 'Set a new password',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isInvite
                    ? 'Your account is ready. Choose a password and you will be '
                          'signed in — nobody else ever sees it.'
                    : 'Choose a new password. You will be signed in once it is '
                          'saved.',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 24),
              LabeledField(
                label: 'New password',
                controller: _pw,
                placeholder: 'At least ${AppState.minPasswordLength} characters',
                obscure: true,
                error: s.spErr.isNotEmpty,
                onChanged: s.setSpPw,
              ),
              const SizedBox(height: 14),
              LabeledField(
                label: 'Confirm password',
                controller: _confirm,
                placeholder: 'Type it again',
                obscure: true,
                error: s.spErr.isNotEmpty,
                onChanged: s.setSpConfirm,
              ),
              if (s.spErr.isNotEmpty) ...[
                const SizedBox(height: 14),
                ErrorBanner(message: s.spErr),
              ],
              const SizedBox(height: 24),
              PrimaryPillButton(
                label: s.savingPassword ? 'Saving…' : 'Save and continue',
                loading: s.savingPassword,
                onPressed: s.savingPassword ? null : s.submitNewPassword,
              ),
              const SizedBox(height: 22),
              const InfoCard(
                body:
                    'This link works once. If you close the app before saving, '
                    'use “Forgot password” on the sign-in screen to get another.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
