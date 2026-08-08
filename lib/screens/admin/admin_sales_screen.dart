import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_bits.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../theme/status_styles.dart';
import '../../models/sale_record.dart';

class AdminSalesScreen extends StatefulWidget {
  const AdminSalesScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AdminSalesScreen> createState() => _AdminSalesScreenState();
}

class _AdminSalesScreenState extends State<AdminSalesScreen> {
  late final TextEditingController _q;

  @override
  void initState() {
    super.initState();
    _q = TextEditingController(text: widget.state.q);
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return Column(
      children: [
        const BrandHeader(eyebrow: 'Admin', title: 'All network sales'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: SearchField(
            controller: _q,
            placeholder: 'Search serial, farmer or dealer',
            onChanged: s.setQ,
          ),
        ),
        Expanded(
          child: Builder(
            builder: (context) {
              final sales = s.networkSalesFiltered;
              if (sales.isEmpty) {
                return EmptyState(
                  icon: s.q.isEmpty ? AppIcons.receipt : AppIcons.search,
                  title: s.q.isEmpty ? 'No sales yet' : 'No matches',
                  body: s.q.isEmpty
                      ? 'Sales recorded by dealers across the network appear here.'
                      : 'Nothing matches “${s.q}”.',
                );
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                children: [
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0; i < sales.length; i++)
                          EntranceIn(
                            key: ValueKey(sales[i].id),
                            index: i,
                            offset: 8,
                            child: CardListRow(
                              showDivider: i != sales.length - 1,
                              onTap: () => s.openSale(sales[i]),
                              child: _saleRow(sales[i]),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _saleRow(SaleRecord sale) {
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
