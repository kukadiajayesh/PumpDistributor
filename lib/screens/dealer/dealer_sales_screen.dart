import 'package:flutter/material.dart';
import '../../widgets/bottom_nav.dart' show kNavNotchDepth;
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_bits.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../widgets/sales_load_note.dart';
import '../../theme/status_styles.dart';

class DealerSalesScreen extends StatefulWidget with PinnedHeaderScreen {
  const DealerSalesScreen({super.key, required this.state});
  final AppState state;

  @override
  State<DealerSalesScreen> createState() => _DealerSalesScreenState();
}

class _DealerSalesScreenState extends State<DealerSalesScreen> {
  late final TextEditingController _q;
  int _shown = ShowMoreButton.step;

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
    return ScreenFrame(
      header: BrandHeader(
        eyebrow: 'Dealer',
        title: 'My sales',
        trailing: CircleIconButton(
          icon: const AppIcon(AppIcons.sliders, size: 17),
          label: 'Filter',
          onTap: s.openSalesFilter,
          background: Colors.white.withValues(alpha: 0.08),
          foreground: Colors.white,
          border: Colors.white.withValues(alpha: 0.25),
          badge: s.salesFiltersActive,
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: SearchField(
              controller: _q,
              placeholder: 'Search serial, farmer or mobile',
              onChanged: (v) {
                _shown = ShowMoreButton.step;
                s.setQ(v);
              },
            ),
          ),
          SalesLoadNote(state: s),
          Expanded(
            child: Builder(
              builder: (context) {
                final all = s.mySalesFiltered;
                final sales = all.take(_shown).toList();
                if (sales.isEmpty) {
                  final narrowed = s.q.isNotEmpty || s.salesFiltersActive;
                  final searching = s.loadingAllSales;
                  return EmptyState(
                    icon: narrowed ? AppIcons.search : AppIcons.receipt,
                    title: searching
                        ? (narrowed ? 'Searching…' : 'Loading sales…')
                        : narrowed
                        ? 'No matches'
                        : 'No sales yet',
                    body: searching
                        ? 'This can take a moment.'
                        : narrowed
                        ? (s.q.isEmpty
                              ? 'No sales match these filters.'
                              : 'Nothing matches “${s.q}”.')
                        : 'Sales you record show up here with their warranty.',
                  );
                }
                return ListView(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + kNavNotchDepth),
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
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            sales[i].serial,
                                            style: monoStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.forest,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            sales[i].farmerName,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            sales[i].invoicePath == null
                                                ? 'no invoice'
                                                : 'invoice attached',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        StatusPill(
                                          label:
                                              '${sales[i].warrantyMonths} MONTHS',
                                          tint: warrantyTint(
                                            sales[i].warrantyMonths,
                                          ).tint,
                                          color: warrantyTint(
                                            sales[i].warrantyMonths,
                                          ).color,
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          'to ${sales[i].warrantyEndLabel}',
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
                            ),
                        ],
                      ),
                    ),
                    if (all.length > sales.length)
                      ShowMoreButton(
                        shown: sales.length,
                        total: all.length,
                        onPressed: () =>
                            setState(() => _shown += ShowMoreButton.step),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
