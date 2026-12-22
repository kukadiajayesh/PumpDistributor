import 'package:flutter/material.dart';
import '../../services/biometric_service.dart' show UnlockMethod;
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// Covers a signed-in session until the fingerprint check passes. Shown over
/// the app on launch and after it has sat in the background, when the user
/// turned fingerprint unlock on.
class LockScreen extends StatelessWidget {
  const LockScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    return Material(
      color: AppColors.forest,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
              const Spacer(flex: 2),
              const Image(
                image: AssetImage('assets/vedarya-logo-alpha.png'),
                width: 180,
                fit: BoxFit.contain,
                semanticLabel: 'Vedarya Submersible Pumps',
              ),
              const SizedBox(height: 40),
              GestureDetector(
                onTap: s.bioBusy ? null : s.unlock,
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.1),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.4),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: s.bioBusy
                      ? const SizedBox(
                          width: 26,
                          height: 26,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            valueColor: AlwaysStoppedAnimation(Colors.white),
                          ),
                        )
                      : AppIcon(
                          s.unlockMethod == UnlockMethod.faceId
                              ? AppIcons.scanFace
                              : AppIcons.fingerprint,
                          color: Colors.white,
                          size: 40,
                        ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'App locked',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                s.bioErr.isNotEmpty
                    ? s.bioErr
                    : 'Use ${s.unlockMethod.phrase} to unlock.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: Colors.white.withValues(alpha: 0.75),
                ),
              ),
              const SizedBox(height: 28),
              PrimaryPillButton(
                label: s.bioBusy
                    ? 'Waiting for ${s.unlockMethod.phrase}…'
                    : 'Unlock',
                background: AppColors.goldFill,
                foreground: AppColors.forest,
                loading: s.bioBusy,
                onPressed: s.bioBusy ? null : s.unlock,
              ),
              const Spacer(flex: 3),
              TextButton(
                onPressed: s.bioBusy ? null : s.unlockWithPassword,
                child: Text(
                  'Use password instead',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.8),
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}
