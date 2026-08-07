import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class SentScreen extends StatelessWidget {
  const SentScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.green.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const AppIcon(
                AppIcons.check,
                size: 34,
                strokeWidth: 2.2,
                color: AppColors.green,
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Check your email',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            RichText(
              textAlign: TextAlign.center,
              text: TextSpan(
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  height: 1.6,
                ),
                children: [
                  const TextSpan(text: 'We sent a reset link to '),
                  TextSpan(
                    text: state.fpEmailShown,
                    style: const TextStyle(
                      color: AppColors.forest,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const TextSpan(
                    text: '. Open it on this device to set a new password.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
            PrimaryPillButton(
              label: 'Back to sign in',
              onPressed: () => state.go('login'),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: state.sendingReset ? null : state.sendReset,
              child: Text(
                state.sendingReset ? 'Sending…' : 'Resend link',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.gold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
