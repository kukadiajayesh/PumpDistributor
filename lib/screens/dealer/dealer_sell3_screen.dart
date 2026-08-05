import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/upload_toggle.dart';

class DealerSell3Screen extends StatelessWidget {
  const DealerSell3Screen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          BackTitleBar(
            title: 'Attach invoice',
            subtitle: 'STEP 3 OF 3 · REQUIRED',
            onBack: () => s.go('lSell2'),
          ),
          const StepProgressBar(fraction: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: UploadTile(
                          icon: const AppIcon(AppIcons.receipt, size: 16),
                          label: 'TAKE PHOTO',
                          onTap: s.attachPhoto,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: UploadTile(
                          // The design labels this tile with the word "PDF", not a glyph.
                          icon: const Text(
                            'PDF',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.orange,
                            ),
                          ),
                          label: 'UPLOAD FILE',
                          iconColor: AppColors.orange,
                          iconBg: AppColors.orange.withValues(alpha: 0.16),
                          onTap: s.attachPdf,
                        ),
                      ),
                    ],
                  ),
                  if (s.sInvoice.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    AttachedFileTile(
                      name: s.sInvoice,
                      meta: s.sInvoiceMeta,
                      onClear: s.clearInvoice,
                    ),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.pageBackground,
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const EyebrowLabel('Review'),
                        const SizedBox(height: 9),
                        _kv('Serial', s.sSerialShown, mono: true),
                        const SizedBox(height: 8),
                        _kv('Farmer', s.sNameShown),
                        const SizedBox(height: 8),
                        _kv('Mobile', s.sMobileShown),
                        const SizedBox(height: 8),
                        _kv('Warranty', '${s.sWarranty} months · to ${s.sEnd}'),
                      ],
                    ),
                  ),
                  if (s.sInvErr.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      s.sInvErr,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.red,
                        fontWeight: FontWeight.w600,
                        height: 1.45,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  PrimaryPillButton(
                    label: s.saving ? 'Saving…' : 'Complete sale',
                    loading: s.saving,
                    onPressed: s.saving ? null : s.completeSale,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kv(String k, String v, {bool mono = false}) {
    return KeyValueRow(label: k, value: v, mono: mono);
  }
}
