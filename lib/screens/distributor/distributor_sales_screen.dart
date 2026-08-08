import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_bits.dart';
import '../../widgets/headers.dart';
import '../../theme/status_styles.dart';
import '../../models/sale_record.dart';

class DistributorSalesScreen extends StatelessWidget {
  const DistributorSalesScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const BrandHeader(
          eyebrow: 'Distributor · read only',
          title: 'Sales in my network',
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Text(
            "Sales recorded by your 12 dealers. You cannot edit a dealer's sale.",
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            children: [
              if (state.networkSales.isEmpty)
                const EmptyState(
                  icon: AppIcons.receipt,
                  title: 'No sales yet',
                  body: 'Sales recorded by your dealers will appear here.',
                )
              else
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < state.networkSales.length; i++)
                        EntranceIn(
                          index: i,
                          offset: 8,
                          child: CardListRow(
                            showDivider: i != state.networkSales.length - 1,
                            onTap: () => state.openSale(state.networkSales[i]),
                            child: _row(state.networkSales[i]),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(SaleRecord sale) {
    final tint = warrantyTint(sale.warrantyMonths);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                sale.serial,
                style: monoStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.forest,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                sale.farmerName,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${sale.dealerName ?? sale.dealerOrgId} · ${sale.soldOnLabel}',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            StatusPill(
              label: '${sale.warrantyMonths} MONTHS',
              tint: tint.tint,
              color: tint.color,
            ),
            const SizedBox(height: 5),
            Text(
              'to ${sale.warrantyEndLabel}',
              style: const TextStyle(
                fontSize: 10,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
