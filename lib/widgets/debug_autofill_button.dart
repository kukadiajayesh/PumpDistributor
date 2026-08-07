import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// A compact "fill with test data" affordance for the create-organisation
/// forms. Renders nothing outside debug builds, so it cannot reach a release
/// APK even if a screen forgets to guard it.
class DebugAutofillButton extends StatelessWidget {
  const DebugAutofillButton({
    super.key,
    required this.onPressed,
    this.label = 'Autofill test data',
  });

  final VoidCallback onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) return const SizedBox.shrink();

    // The gap lives inside the button so the release build — where this
    // collapses to nothing — keeps the form's original spacing.
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.auto_fix_high, size: 15),
          label: Text(
            '$label · debug',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.gold,
            backgroundColor: AppColors.cream,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.pill),
              side: const BorderSide(color: AppColors.border),
            ),
          ),
        ),
      ),
    );
  }
}
