import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_bits.dart';
import '../../widgets/headers.dart';
import '../../models/metrics.dart';

class AdminReportsScreen extends StatelessWidget {
  const AdminReportsScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final chart = state.salesChart;
    final exports = state.exportRows;
    return Column(
      children: [
        const NavyHeader(eyebrow: 'Admin', title: 'Reports & export'),
        Expanded(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const EyebrowLabel('Sales · last 6 months'),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 112,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (final b in chart) ...[
                                Builder(
                                  builder: (context) {
                                    // Scaled against the tallest month, so the
                                    // chart reads the same at any volume.
                                    final pct = MonthlySales.heightPct(b, chart);
                                    return Expanded(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          Text(
                                            '${b.value}',
                                            style: const TextStyle(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          // The bar takes its share of whatever height is left once the
                                          // value and month labels are laid out — a plain
                                          // FractionallySizedBox would get an unbounded main-axis
                                          // constraint here and assert.
                                          if (pct < 100) Spacer(flex: 100 - pct),
                                          if (pct > 0)
                                            Expanded(
                                              flex: pct,
                                              child: Container(
                                                width: double.infinity,
                                                decoration: BoxDecoration(
                                                  color: b.isCurrent
                                                      ? AppColors.navy
                                                      : AppColors.cerulean
                                                            .withValues(
                                                              alpha: 0.3,
                                                            ),
                                                  borderRadius:
                                                      const BorderRadius.vertical(
                                                        top: Radius.circular(6),
                                                      ),
                                                ),
                                              ),
                                            ),
                                          const SizedBox(height: 6),
                                          Text(
                                            b.month,
                                            style: const TextStyle(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textFaint,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(width: 8),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Export',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0; i < exports.length; i++)
                          CardListRow(
                            showDivider: i != exports.length - 1,
                            onTap: () => state.flash(
                              '${exports[i].name}.csv exported to Downloads',
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: AppColors.cerulean.withValues(
                                      alpha: 0.10,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      AppRadii.sm,
                                    ),
                                  ),
                                  child: const Text(
                                    'CSV',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.cerulean,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        exports[i].name,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        exports[i].rows,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const AppIcon(
                                  AppIcons.arrowDown,
                                  size: 18,
                                  color: AppColors.iconMuted,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (state.toast.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    ToastBanner(message: state.toast),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
