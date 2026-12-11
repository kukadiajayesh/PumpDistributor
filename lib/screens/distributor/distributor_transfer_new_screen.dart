import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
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
  late final TextEditingController _start, _end;

  @override
  void initState() {
    super.initState();
    _start = TextEditingController(text: widget.state.dtStart);
    _end = TextEditingController(text: widget.state.dtEnd);
  }

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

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
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const EyebrowLabel('Serial range'),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          // Shows the block the dealer can actually draw from,
                          // so the range hint matches real holdings.
                          s.stockRanges.isEmpty
                              ? 'No stock available'
                              : 'Available ${s.stockRanges.first.rangeLabel}',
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
                  const SizedBox(height: 9),
                  PlainField(
                    controller: _start,
                    placeholder: 'From 06260001',
                    mono: true,
                    height: 52,
                    fontSize: 17,
                    error: s.dtErr.isNotEmpty,
                    keyboardType: TextInputType.number,
                    onChanged: s.setDtStart,
                  ),
                  const SizedBox(height: 8),
                  PlainField(
                    controller: _end,
                    placeholder: 'To 06260050',
                    mono: true,
                    height: 52,
                    fontSize: 17,
                    error: s.dtErr.isNotEmpty,
                    keyboardType: TextInputType.number,
                    onChanged: s.setDtEnd,
                  ),
                  if (s.dtCount != '—') ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.pageBackground,
                        borderRadius: BorderRadius.circular(AppRadii.sm),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Units to send',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            s.dtCount,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.forest,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (s.dtSerials.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final serial in s.dtSerials)
                          SerialChip(text: serial),
                      ],
                    ),
                    if (s.dtSerialsRemaining > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        '+ ${s.dtSerialsRemaining} more serial'
                        '${s.dtSerialsRemaining == 1 ? '' : 's'} not shown',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.gold,
                        ),
                      ),
                    ],
                  ],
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
