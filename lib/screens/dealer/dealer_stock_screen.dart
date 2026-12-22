import 'package:flutter/material.dart';
import '../../widgets/bottom_nav.dart' show kNavNotchDepth;
import '../../models/stock.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../util/test_tools.dart';
import '../../widgets/common.dart';

class DealerStockScreen extends StatelessWidget with PinnedHeaderScreen {
  const DealerStockScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    return ScreenFrame(
      header: Container(
        width: double.infinity,
        color: AppColors.header,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'DEALER',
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
                  '${s.stockCount}',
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
                      'serials ready to sell',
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
          if (kTestTools)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  onPressed: s.toggleStockEmpty,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                  ),
                  child: Text(
                    s.stockEmpty ? 'Show stocked state' : 'Show empty state',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + kNavNotchDepth),
              child: _body(s),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(AppState s) {
    if (s.stockError.isNotEmpty) {
      return ErrorBanner(message: s.stockError);
    }
    // First load only — a refresh keeps the previous list on screen.
    if (s.stock == null && s.loadingStock) {
      return const Padding(
        padding: EdgeInsets.only(top: 40),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (s.stockIsEmpty) {
      return const EmptyState(
        icon: AppIcons.package,
        title: 'No stock on hand',
        body:
            "You've sold everything you were sent. Ask your distributor to send another serial range.",
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, range) in s.stockRanges.indexed) ...[
          EntranceIn(index: i, child: _rangeCard(s, range)),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _rangeCard(AppState s, StockRange range) {
    // Only the serials that fall inside this block get chips under it.
    final serials = s.stockSerials
        .where(
          (x) => x.compareTo(range.start) >= 0 && x.compareTo(range.end) <= 0,
        )
        .toList();
    final remaining = range.count - serials.length;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (range.sourceLabel.isNotEmpty) ...[
            EyebrowLabel(range.sourceLabel),
            const SizedBox(height: 7),
          ],
          Text(
            range.rangeLabel,
            style: monoStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          if (serials.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final serial in serials)
                  SerialChip(text: serial, borderColor: Colors.transparent),
              ],
            ),
          ],
          if (remaining > 0) ...[
            const SizedBox(height: 12),
            Text(
              '+ $remaining more serial${remaining == 1 ? '' : 's'}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.gold,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
