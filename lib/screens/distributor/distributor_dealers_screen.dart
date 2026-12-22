import 'package:flutter/material.dart';
import '../../widgets/bottom_nav.dart' show kNavNotchDepth;
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_bits.dart';
import '../../widgets/headers.dart';

class DistributorDealersScreen extends StatelessWidget with PinnedHeaderScreen {
  const DistributorDealersScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ScreenFrame(
      header: BrandHeader(
        eyebrow: 'Distributor',
        title: 'My dealers',
        trailing: HeaderPillButton(
          label: '+ Add',
          onTap: () => state.go('dDealerNew'),
        ),
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Text(
              'You only see dealers you created. Admin sees all.',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ),
          Expanded(
            child: state.dealers.isEmpty
                ? const EmptyState(
                    icon: AppIcons.users,
                    title: 'No dealers yet',
                    body: 'Add a dealer to start sending them stock.',
                  )
                : ListView(
                    padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + kNavNotchDepth),
                    children: [
                      for (final (i, d) in state.dealers.indexed) ...[
                        // The cards were inert; tapping one now opens the manage sheet
                        // for that dealer.
                        EntranceIn(
                          key: ValueKey(d.id),
                          index: i,
                          child: TapScale(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => state.openManage(d),
                              child: AppCard(
                                child: Row(
                                  children: [
                                    InitialsBadge(
                                      text: d.initials,
                                      imagePath: d.avatarPath,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            d.name,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${d.place} · ${d.mobile}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${d.stockCount} in stock · ${d.soldCount} sold',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.gold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
