import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../widgets/sale_ranges.dart';
import '../../widgets/upload_toggle.dart';
import '../../theme/app_motion.dart';

class AdminTransferNewScreen extends StatefulWidget with PinnedHeaderScreen {
  const AdminTransferNewScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AdminTransferNewScreen> createState() => _AdminTransferNewScreenState();
}

class _AdminTransferNewScreenState extends State<AdminTransferNewScreen> {
  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return ScreenFrame(
      background: Colors.white,
      header: BackTitleBar(title: 'New stock transfer', onBack: s.back),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const EyebrowLabel('Send to distributor'),
                  const SizedBox(height: 9),
                  PickerField(
                    placeholder: 'Type a distributor name',
                    title: s.tToOrg?.name,
                    subtitle: s.tToOrg == null
                        ? null
                        : '${s.tToOrg!.place} · ${s.tToOrg!.stockCount} in stock',
                    onTap: s.openDistributorPicker,
                  ),
                  const SizedBox(height: 16),
                  if (s.tTo.isNotEmpty)
                    OwedReplacementsPanel(
                      state: s,
                      form: SaleForm.admin,
                      recipientId: s.tTo,
                      error: s.tErr.isNotEmpty && s.tToOrg != null,
                    ),
                  const EyebrowLabel('Serial ranges'),
                  const SizedBox(height: 9),
                  SaleRangesEditor(
                    state: s,
                    form: SaleForm.admin,
                    error: s.tErr.isNotEmpty && s.tToOrg != null,
                  ),
                  const SizedBox(height: 18),
                  const EyebrowLabel('Invoice (optional)'),
                  const SizedBox(height: 9),
                  InvoiceAttachSection(
                    invoiceBytes: s.tInvoiceBytes,
                    invoiceMeta: s.tInvoiceMeta,
                    attaching: s.tAttachingInvoice,
                    error: s.tInvoiceErr,
                    onTakePhoto: s.attachTransferPhoto,
                    onChoosePhoto: s.attachTransferFromGallery,
                    onClear: s.clearTransferInvoice,
                  ),
                  const SizedBox(height: 16),
                  const InfoCard(
                    title: 'How ranges work',
                    body:
                        'Add one range per block of serials, each with its product type. As the manufacturer, Admin can send any range with no ownership check — units already sold, returned or replaced are left untouched.',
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
                if (s.tErr.isNotEmpty) ...[
                  ErrorBanner(message: s.tErr),
                  const SizedBox(height: 12),
                ],
                PrimaryPillButton(
                  label: s.creatingTransfer ? 'Sending…' : 'Send stock',
                  loading: s.creatingTransfer,
                  onPressed: s.creatingTransfer ? null : s.createTransfer,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
