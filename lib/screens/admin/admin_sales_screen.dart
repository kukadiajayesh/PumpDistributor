import 'dart:math' as math;

import 'package:flutter/material.dart';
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
import '../../models/metrics.dart';
import '../../models/sale_record.dart';

class AdminSalesScreen extends StatefulWidget with PinnedHeaderScreen {
  const AdminSalesScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AdminSalesScreen> createState() => _AdminSalesScreenState();
}

class _AdminSalesScreenState extends State<AdminSalesScreen> {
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
        eyebrow: 'Admin',
        title: 'All network sales',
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
              placeholder: 'Search serial, farmer or dealer',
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
                final all = s.networkSalesFiltered;
                final sales = all.take(_shown).toList();
                // The chart scrolls away with the list rather than sitting
                // pinned above it — it lives inside the same ListView as the
                // rows (or the empty state) instead of the fixed header area.
                final chart = s.salesChart.isNotEmpty
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _SalesChartCard(chart: s.salesChartFiltered),
                      )
                    : null;
                if (sales.isEmpty) {
                  final narrowed = s.q.isNotEmpty || s.salesFiltersActive;
                  final searching = s.loadingAllSales;
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                    children: [
                      if (chart != null) chart,
                      EmptyState(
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
                            : 'Sales recorded by dealers across the network appear here.',
                      ),
                    ],
                  );
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                  children: [
                    if (chart != null) chart,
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

/// Moved here from the (now removed) Reports & export screen — the only
/// thing on that screen worth keeping was this chart, and it reads more
/// naturally alongside the sales it's summarising.
class _SalesChartCard extends StatelessWidget {
  const _SalesChartCard({required this.chart});
  final List<MonthlySales> chart;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const EyebrowLabel('Sales · last 6 months'),
          const SizedBox(height: 16),
          SizedBox(
            height: 112,
            child: LayoutBuilder(
              builder: (context, box) {
                // Bars share the card's width so every month shows; only a
                // chart too narrow to read that way scrolls instead.
                const gap = 8.0;
                final barWidth = math.max(
                  32.0,
                  (box.maxWidth - gap * (chart.length - 1)) / chart.length,
                );
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  // Reversed so a chart wider than the card opens on its most
                  // recent (rightmost) month rather than the oldest one.
                  reverse: true,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final (i, b) in chart.indexed) ...[
                        if (i > 0) const SizedBox(width: gap),
                        Builder(
                          builder: (context) {
                            // Scaled against the tallest month, so the chart
                            // reads the same at any volume.
                            final pct = MonthlySales.heightPct(b, chart);
                            return SizedBox(
                              width: barWidth,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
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
                                  // The bar takes its share of whatever height is
                                  // left once the value and month labels are laid
                                  // out — a plain FractionallySizedBox would get
                                  // an unbounded main-axis constraint here and
                                  // assert.
                                  if (pct < 100) Spacer(flex: 100 - pct),
                                  if (pct > 0)
                                    Expanded(
                                      flex: pct,
                                      child: Container(
                                        width: double.infinity,
                                        decoration: BoxDecoration(
                                          color: b.isCurrent
                                              ? AppColors.forest
                                              : AppColors.gold.withValues(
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
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
