import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_bits.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../data/mock_data.dart';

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
        const NavyHeader(eyebrow: 'Admin', title: 'All network sales'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: SearchField(
            controller: _q,
            placeholder: 'Search serial, farmer or dealer',
            onChanged: s.setQ,
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            children: [
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < kSales.length; i++)
                      CardListRow(
                        showDivider: i != kSales.length - 1,
                        onTap: () => s.go('lSaleDetail'),
                        child: _saleRow(kSales[i]),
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

  Widget _saleRow(Sale sale) {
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
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                sale.farmer,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${sale.dealer} · ${sale.date}',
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
              label: '${sale.months} MONTHS',
              tint: sale.tint.tint,
              color: sale.tint.color,
            ),
            const SizedBox(height: 5),
            Text(
              'to ${sale.end}',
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
