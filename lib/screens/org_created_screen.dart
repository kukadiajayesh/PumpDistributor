import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Confirms that an organization was onboarded and says where its invite went.
///
/// One widget behind two screen ids — `aDistDone` after an admin creates a
/// distributor, `dDealerDone` after a distributor creates a dealer — the way
/// `NotificationsScreen` already serves all three roles. The role prefix on the
/// id is what keeps `AppState.sectionRole` putting the right shell around it.
///
/// There is no password to show, here or anywhere: the account is created
/// without one, and what goes out by mail is a single-use link the recipient
/// uses to choose their own. What this screen reports is only whether that mail
/// was accepted, and it says so honestly when it was not — an unopened account
/// is recoverable, but only if the person who created it knows to go and resend
/// the link.
class OrgCreatedScreen extends StatelessWidget {
  const OrgCreatedScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final isDealer = s.orgDoneIsDealer;
    final noun = isDealer ? 'Dealer' : 'Distributor';

    return Container(
      color: AppColors.forest,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const AppIcon(
                  AppIcons.check,
                  size: 46,
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                '$noun created',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                s.orgDoneSent
                    ? 'They will get an email to set their own password.'
                    : 'The account exists, but the email did not go out.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white.withValues(alpha: 0.78),
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 24),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    EyebrowLabel('$noun ID'),
                    const SizedBox(height: 8),
                    Text(
                      s.orgDoneId,
                      style: monoStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: AppColors.forest,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(height: 1),
                    ),
                    KeyValueRow(
                      label: isDealer ? 'Shop' : 'Business',
                      value: s.orgDoneName,
                    ),
                    const SizedBox(height: 14),
                    if (s.orgDoneSent) _sentTo(s) else _notSent(s),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              PrimaryPillButton(
                label: isDealer ? 'Back to dealers' : 'Back to distributors',
                background: AppColors.goldFill,
                foreground: AppColors.forest,
                onPressed: () => s.go(s.orgDoneBack, asRoot: true),
              ),
              const SizedBox(height: 12),
              Center(
                child: TextButton(
                  onPressed: () => s.go(isDealer ? 'dDash' : 'aDash'),
                  child: Text(
                    'Back to home',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The happy path: a single-use set-password link reached the address on the
  /// form.
  Widget _sentTo(AppState s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const AppIcon(AppIcons.send, size: 14, color: AppColors.green),
            const SizedBox(width: 7),
            const Expanded(child: EyebrowLabel('Invite sent to')),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          s.orgDoneEmail,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.green,
            height: 1.4,
          ),
        ),
        // Nothing actually left the device on the demo backend. Saying so keeps
        // a debug run from reading as proof that delivery works.
        if (s.orgDoneSimulated && kDebugMode) ...[
          const SizedBox(height: 8),
          const Text(
            'Demo mode — no email was really sent.',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textFaint,
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }

  /// Delivery failed after the account was already created. Point at the
  /// recovery path rather than leaving the record looking finished.
  Widget _notSent(AppState s) {
    final note = s.orgDoneNote;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.orange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadii.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const EyebrowLabel(
            'Email not delivered',
            color: AppColors.orangeDark,
          ),
          const SizedBox(height: 5),
          Text(
            s.orgDoneEmail,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            note.isEmpty
                ? 'Open this record from the list and use “Resend password '
                      'link” to try again.'
                : '$note Open this record from the list and use “Resend '
                      'password link” to try again.',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
