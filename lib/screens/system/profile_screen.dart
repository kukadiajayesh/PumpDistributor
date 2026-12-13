import 'package:flutter/material.dart';
import '../../models/profile_view.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_bits.dart';
import '../../widgets/upload_toggle.dart';

class ProfileScreen extends StatelessWidget with PinnedHeaderScreen {
  const ProfileScreen({super.key, required this.state});
  final AppState state;

  /// Null for a display-only row, which is what keeps its chevron off.
  VoidCallback? _actionFor(ProfileAction? action) => switch (action) {
    ProfileAction.yourName => state.openEditName,
    ProfileAction.companyDetails => state.openEditCompany,
    ProfileAction.changePassword => state.openChangePassword,
    null => null,
  };

  @override
  Widget build(BuildContext context) {
    final pf = state.profile;
    return ScreenFrame(
      header: Container(
        width: double.infinity,
        color: AppColors.header,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleIconButton(
              icon: const AppIcon(AppIcons.arrowLeft, size: 20),
              onTap: state.back,
              background: Colors.white.withValues(alpha: 0.08),
              foreground: Colors.white,
              border: Colors.white.withValues(alpha: 0.25),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                InitialsBadge(
                  text: pf.initials,
                  size: 56,
                  background: const Color(0x29FFFFFF),
                  foreground: Colors.white,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pf.name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        pf.meta1,
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white.withValues(alpha: 0.78),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        pf.meta2,
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white.withValues(alpha: 0.78),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          pf.tag.toUpperCase(),
                          style: eyebrowStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  children: [
                    // Only where the device can check a fingerprint or face —
                    // never on the web.
                    if (state.bioAvailable) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: AppShadows.card,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: AppColors.gold.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const AppIcon(
                                AppIcons.fingerprint,
                                color: AppColors.gold,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Fingerprint unlock',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${state.bioOn ? "On" : "Off"} · asks for your fingerprint when the app is opened',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textSecondary,
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TogglePill(
                              value: state.bioOn,
                              onChanged: state.toggleBio,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: AppShadows.card,
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < pf.rows.length; i++)
                            _SettingsRow(
                              row: pf.rows[i],
                              last: i == pf.rows.length - 1,
                              onTap: _actionFor(pf.rows[i].action),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    OutlinePillButton(
                      icon: const AppIcon(AppIcons.logOut, size: 17),
                      label: 'Sign out',
                      foreground: AppColors.red,
                      borderColor: AppColors.red.withValues(alpha: 0.4),
                      onPressed: state.signOut,
                    ),
                    const SizedBox(height: 16),
                    // Named the platform it was built for, on every platform —
                    // an iPhone and a browser both read "ANDROID".
                    const Text(
                      'VERSION 1.0.0',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.8,
                        color: Color(0xFFB0B0B0),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One row of the settings card. Tappable rows get the chevron and the press
/// feedback; display-only rows get neither, so the arrow means something again.
class _SettingsRow extends StatelessWidget {
  const _SettingsRow({required this.row, required this.last, this.onTap});

  final ProfileRow row;
  final bool last;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              row.name,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          Text(
            row.value,
            style: const TextStyle(fontSize: 11, color: AppColors.textFaint),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 6),
            const AppIcon(
              AppIcons.chevronRight,
              color: AppColors.iconMuted,
              size: 18,
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return content;
    return TapScale(
      scale: 0.99,
      child: Material(
        color: Colors.transparent,
        child: InkWell(onTap: onTap, child: content),
      ),
    );
  }
}
