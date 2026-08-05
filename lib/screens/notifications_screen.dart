import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/dashboard_bits.dart';
import '../data/mock_data.dart';

/// Shared notifications screen for both Admin (`aNotif`) and Dealer
/// (`lNotif`) — same layout, different data set, both using `state.back()`
/// exactly as the source does for these two screens.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({
    super.key,
    required this.state,
    required this.notifs,
  });
  final AppState state;
  final List<NotifItem> notifs;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          color: AppColors.navy,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Row(
            children: [
              CircleIconButton(
                icon: const AppIcon(AppIcons.arrowLeft, size: 20),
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
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            children: [
              for (final n in notifs) ...[
                NotifRow(
                  title: n.title,
                  body: n.body,
                  when: n.when,
                  dot: n.dot,
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
