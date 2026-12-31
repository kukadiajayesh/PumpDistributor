import 'package:flutter/material.dart';
import '../../models/stock.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../widgets/sale_ranges.dart';
import '../../widgets/stock_by_model.dart';
import '../../widgets/upload_toggle.dart';
import '../../theme/app_motion.dart';

class DistributorTransferNewScreen extends StatefulWidget
    with PinnedHeaderScreen {
  const DistributorTransferNewScreen({super.key, required this.state});
  final AppState state;

  @override
  State<DistributorTransferNewScreen> createState() =>
      _DistributorTransferNewScreenState();
}

class _DistributorTransferNewScreenState
    extends State<DistributorTransferNewScreen> {
  /// How many stock ranges show before "Show all".
  static const _rangesShown = 6;
  bool _allRanges = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final ranges = s.sellableStockRanges;
    return ScreenFrame(
      background: Colors.white,
      header: BackTitleBar(title: 'Send stock to dealer', onBack: s.back),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const EyebrowLabel('Dealer'),
                  const SizedBox(height: 9),
                  PickerField(
                    placeholder: 'Type a dealer name',
                    title: s.dtToOrg?.name,
                    subtitle: s.dtToOrg == null
                        ? null
                        : '${s.dtToOrg!.place} · ${s.dtToOrg!.stockCount} in stock',
                    onTap: s.openDealerPicker,
                  ),
                  const SizedBox(height: 16),
                  if (s.dtTo.isNotEmpty)
                    OwedReplacementsPanel(
                      state: s,
                      form: SaleForm.distributor,
                      recipientId: s.dtTo,
                      error: s.dtErr.isNotEmpty && s.dtToOrg != null,
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const EyebrowLabel('Serial ranges'),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          // The blocks this distributor can actually draw
                          // from, so the ranges typed match real holdings.
                          s.stockRanges.isEmpty
                              ? 'No stock available'
                              : '${s.stockCount} in stock',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.gold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (s.stockByModel.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    StockByModelChips(items: s.stockByModel),
                  ],
                  if (ranges.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final r
                            in _allRanges ? ranges : ranges.take(_rangesShown))
                          _rangeChip(s, r),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Tap a range to send all of it.',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        if (ranges.length > _rangesShown)
                          TextButton(
                            onPressed: () =>
                                setState(() => _allRanges = !_allRanges),
                            child: Text(
                              _allRanges
                                  ? 'Show fewer'
                                  : 'Show all ${ranges.length} ranges',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.gold,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  SaleRangesEditor(
                    state: s,
                    form: SaleForm.distributor,
                    error: s.dtErr.isNotEmpty && s.dtToOrg != null,
                  ),
                  const SizedBox(height: 18),
                  const EyebrowLabel('Invoice (optional)'),
                  const SizedBox(height: 9),
                  InvoiceAttachSection(
                    invoiceBytes: s.dtInvoiceBytes,
                    invoiceMeta: s.dtInvoiceMeta,
                    attaching: s.dtAttachingInvoice,
                    error: s.dtInvoiceErr,
                    onTakePhoto: s.attachDealerTransferPhoto,
                    onChoosePhoto: s.attachDealerTransferFromGallery,
                    onClear: s.clearDealerTransferInvoice,
                  ),
                ],
              ),
            ),
          ),
          // Pinned below the scroll area so the button stays reachable once
          // the serial preview grows the content past the viewport.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (s.dtErr.isNotEmpty) ...[
                  ErrorBanner(message: s.dtErr),
                  const SizedBox(height: 12),
                ],
                PrimaryPillButton(
                  label: s.creatingTransfer ? 'Sending…' : 'Send stock',
                  loading: s.creatingTransfer,
                  onPressed: s.creatingTransfer ? null : s.createDealerTransfer,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// A block of held stock; filled in while it is on the form.
  Widget _rangeChip(AppState s, StockRange range) {
    final onForm = s.rangeForStock(SaleForm.distributor, range) != null;
    return SerialChip(
      text: range.rangeLabel,
      onTap: () => s.toggleStockRange(SaleForm.distributor, range),
      background: onForm ? AppColors.forest : AppColors.pageBackground,
      foreground: onForm ? Colors.white : AppColors.textPrimary,
      borderColor: onForm ? AppColors.forest : const Color(0xFFE7E5EB),
    );
  }
}
