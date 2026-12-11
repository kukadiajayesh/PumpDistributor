import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/upload_toggle.dart';
import '../../theme/app_motion.dart';

class DealerSell3Screen extends StatelessWidget with PinnedHeaderScreen {
  const DealerSell3Screen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    return ScreenFrame(
      background: Colors.white,
      header: BackTitleBar(
        title: 'Attach invoice',
        subtitle: 'STEP 3 OF 3 · REQUIRED',
        onBack: s.back,
      ),
      body: Column(
        children: [
          const StepProgressBar(fraction: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Once a file is attached, its summary tile replaces the
                  // attach options rather than sitting alongside them.
                  if (s.sInvoice.isEmpty)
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
                    )
                  else
                    AttachedFileTile(
                      name: s.sInvoice,
                      meta: s.sInvoiceMeta,
                      onClear: s.clearInvoice,
                    ),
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
                ],
              ),
            ),
          ),
          // Pinned to the bottom rather than sitting at the end of the
          // scroll: the review card can push the button off screen.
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
                if (s.sInvErr.isNotEmpty) ...[
                  ErrorBanner(message: s.sInvErr),
                  const SizedBox(height: 12),
                ],
                PrimaryPillButton(
                  label: s.saving ? 'Saving…' : 'Complete sale',
                  loading: s.saving,
                  onPressed: s.saving ? null : s.completeSale,
                ),
              ],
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
