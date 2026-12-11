import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../widgets/upload_toggle.dart';
import '../../theme/app_motion.dart';

class AdminTransferNewScreen extends StatefulWidget with PinnedHeaderScreen {
  const AdminTransferNewScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AdminTransferNewScreen> createState() => _AdminTransferNewScreenState();
}

class _AdminTransferNewScreenState extends State<AdminTransferNewScreen> {
  late final TextEditingController _start, _end;

  @override
  void initState() {
    super.initState();
    _start = TextEditingController(text: widget.state.tStart);
    _end = TextEditingController(text: widget.state.tEnd);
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
                  const SizedBox(height: 10),
                  const EyebrowLabel('Serial number range'),
                  const SizedBox(height: 9),
                  PlainField(
                    controller: _start,
                    placeholder: 'From 06260001',
                    mono: true,
                    height: 52,
                    fontSize: 17,
                    error: s.tErr.isNotEmpty,
                    keyboardType: TextInputType.number,
                    onChanged: s.setTStart,
                  ),
                  const SizedBox(height: 8),
                  PlainField(
                    controller: _end,
                    placeholder: 'To 06260100',
                    mono: true,
                    height: 52,
                    fontSize: 17,
                    error: s.tErr.isNotEmpty,
                    keyboardType: TextInputType.number,
                    onChanged: s.setTEnd,
                  ),
                  if (s.tCount != '—') ...[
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
                            'Units in this range',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            s.tCount,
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
                  if (s.tSerials.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final serial in s.tSerials)
                          SerialChip(text: serial),
                      ],
                    ),
                    if (s.tSerialsRemaining > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        '+ ${s.tSerialsRemaining} more serial'
                        '${s.tSerialsRemaining == 1 ? '' : 's'} not shown',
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
                        'As the manufacturer, Admin can send any serial range with no ownership check or size limit — units already sold, returned or replaced are the only ones left untouched.',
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
                  label: s.creatingTransfer ? 'Creating…' : 'Create transfer',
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
