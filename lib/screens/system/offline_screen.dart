import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// "No connection" state — built per spec, but not wired to a live
/// connectivity check since this app has no real network/backend layer.
class OfflineScreen extends StatelessWidget {
  const OfflineScreen({super.key, this.onRetry});
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: AppColors.red.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.wifi_off,
                color: AppColors.red.withValues(alpha: 0.7),
                size: 34,
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'No internet connection',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              "This app works online only. Sales, transfers and replacements can't be recorded until you're back on a network.",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 26),
            PrimaryPillButton(label: 'Retry', onPressed: onRetry ?? () {}),
            const SizedBox(height: 22),
            const Text(
              "Nothing you typed is lost — the form stays on screen when the connection returns.",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textFaint,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
