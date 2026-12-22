import 'package:flutter/material.dart';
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
  @override
  Widget build(BuildContext context) {
    final s = widget.state;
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
                  if (s.stockRanges.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final r in s.stockRanges.take(6))
                          SerialChip(text: r.rangeLabel),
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
}
