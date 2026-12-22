import 'package:flutter/material.dart';
import '../../widgets/bottom_nav.dart' show kNavNotchDepth;
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/stock_by_model.dart';

class DistributorStockScreen extends StatelessWidget with PinnedHeaderScreen {
  const DistributorStockScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final ranges = state.stockRanges;
    return ScreenFrame(
      header: Container(
        width: double.infinity,
        color: AppColors.header,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'DISTRIBUTOR',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.3,
                color: Colors.white.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'My stock',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${state.stockCount}',
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Text(
                      'unallocated units in ${ranges.length} '
                      'range${ranges.length == 1 ? '' : 's'}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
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
                padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + kNavNotchDepth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (state.stockError.isNotEmpty)
                      ErrorBanner(message: state.stockError)
                    // First load only: a refresh keeps the last list showing.
                    else if (state.stock == null && state.loadingStock)
                      const Padding(
                        padding: EdgeInsets.only(top: 40),
                        child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    else if (state.stock != null && ranges.isEmpty)
                      const EmptyState(
                        icon: AppIcons.package,
                        title: 'No stock on hand',
                        body: 'Stock sent to you by Admin will appear here.',
                      ),
                    if (state.stockByModel.isNotEmpty) ...[
                      const EyebrowLabel('By product type'),
                      const SizedBox(height: 9),
                      StockByModelChips(items: state.stockByModel),
                      const SizedBox(height: 18),
                      const EyebrowLabel('By range'),
                      const SizedBox(height: 9),
                    ],
                    for (final (i, r) in ranges.indexed) ...[
                      EntranceIn(
                        index: i,
                        child: AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.rangeLabel,
                                style: monoStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                [
                                  '${r.count} units',
                                  if (r.sourceLabel.isNotEmpty) r.sourceLabel,
                                ].join(' · '),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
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
