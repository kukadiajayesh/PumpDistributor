import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../theme/app_icons.dart';
import '../theme/app_motion.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/dashboard_bits.dart';

/// Shared notifications screen for Admin (`aNotif`), Distributor and Dealer
/// (`lNotif`) — same layout, and the rows come from whatever the signed-in
/// organization is addressed by. Uses `state.back()` exactly as the source
/// does for these screens.
class NotificationsScreen extends StatelessWidget with PinnedHeaderScreen {
  const NotificationsScreen({super.key, required this.state});
  final AppState state;

  /// Dot colour per notification kind. The palette lives here rather than in
  /// the database, which only stores the kind key.
  static Color _dotFor(String? kind) => switch (kind) {
    'red' => AppColors.red,
    'green' => AppColors.green,
    'orange' => AppColors.orange,
    // 'cerulean' is a legacy wire value still stored in `notifications.accent`
    // (see supabase/seed.sql); the accent it names is now brand gold. Accept
    // 'gold' too so new rows can use the current name.
    'cerulean' || 'gold' => AppColors.gold,
    _ => AppColors.iconMuted,
  };

  @override
  Widget build(BuildContext context) {
    return ScreenFrame(
      header: Container(
        width: double.infinity,
        color: AppColors.header,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            CircleIconButton(
              icon: const AppIcon(AppIcons.arrowLeft, size: 20),
              label: 'Back',
              onTap: state.back,
              background: Colors.white.withValues(alpha: 0.08),
              foreground: Colors.white,
              border: Colors.white.withValues(alpha: 0.25),
            ),
            const SizedBox(width: 14),
            const Text(
              'Notifications',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: state.notifications.isEmpty
                ? const EmptyState(
                    icon: AppIcons.bell,
                    title: 'Nothing new',
                    body:
                        'Deliveries, faulty returns and warranty alerts show up here.',
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    children: [
                      for (final (i, n) in state.notifications.indexed) ...[
                        EntranceIn(
                          key: ValueKey(n.id),
                          index: i,
                          child: NotifRow(
                            title: n.title,
                            body: n.body,
                            when: n.whenLabel,
                            dot: _dotFor(n.kind),
                            onTap: state.screenForLink(n.link) == null
                                ? null
                                : () => state.openNotificationLink(n.link),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
