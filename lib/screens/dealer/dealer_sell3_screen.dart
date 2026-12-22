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
                  // Once a photo is attached, its summary tile replaces the
                  // attach options rather than sitting alongside them.
                  if (s.sInvoice.isEmpty)
                    Row(
                      children: [
                        Expanded(
                          child: s.sInvAttaching && !s.sInvFromGallery
                              ? const _Attaching()
                              : UploadTile(
                                  icon: const AppIcon(
                                    AppIcons.receipt,
                                    size: 16,
                                  ),
                                  label: 'TAKE PHOTO',
                                  onTap: () {
                                    if (!s.sInvAttaching) s.attachPhoto();
                                  },
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: s.sInvAttaching && s.sInvFromGallery
                              ? const _Attaching()
                              : UploadTile(
                                  icon: const AppIcon(AppIcons.image, size: 16),
                                  label: 'CHOOSE PHOTO',
                                  iconColor: AppColors.orange,
                                  iconBg: AppColors.orange.withValues(
                                    alpha: 0.16,
                                  ),
                                  onTap: () {
                                    if (!s.sInvAttaching) s.attachFromGallery();
                                  },
                                ),
                        ),
                      ],
                    )
                  else
                    AttachedFileTile(
                      name: 'Invoice photo',
                      meta: s.sInvoiceMeta,
                      onClear: s.clearInvoice,
                      previewBytes: s.sInvoiceBytes,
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
                        if (s.sState.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _kv(
                            'Place',
                            [
                              if (s.sCity.isNotEmpty) s.sCity,
                              s.sState,
                            ].join(', '),
                          ),
                        ],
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


class _Attaching extends StatelessWidget {
  const _Attaching();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 104,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.fieldFill,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: const Color(0xFFC7C7C7)),
      ),
      child: const SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(
          strokeWidth: 2.4,
          valueColor: AlwaysStoppedAnimation(AppColors.gold),
        ),
      ),
    );
  }
}
