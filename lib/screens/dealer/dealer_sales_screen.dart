import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_bits.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../data/mock_data.dart';

class DealerSalesScreen extends StatefulWidget {
  const DealerSalesScreen({super.key, required this.state});
  final AppState state;

  @override
  State<DealerSalesScreen> createState() => _DealerSalesScreenState();
}

class _DealerSalesScreenState extends State<DealerSalesScreen> {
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
        const NavyHeader(eyebrow: 'Dealer', title: 'My sales'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: SearchField(
            controller: _q,
            placeholder: 'Search serial, farmer or mobile',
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
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    kSales[i].serial,
                                    style: monoStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.navy,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    kSales[i].farmer,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    'invoice attached',
                                    style: TextStyle(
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
                                  label: '${kSales[i].months} MONTHS',
                                  tint: kSales[i].tint.tint,
                                  color: kSales[i].tint.color,
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'to ${kSales[i].end}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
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
}
