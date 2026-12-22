import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/upload_toggle.dart';
import '../../theme/app_motion.dart';

class AdminReturnDetailScreen extends StatelessWidget with PinnedHeaderScreen {
  const AdminReturnDetailScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final item = state.selectedReturn;
    if (item == null) {
      return const ScreenFrame(
        body: EmptyState(
          icon: AppIcons.rotateCcw,
          title: 'No escalation selected',
          body: 'Pick one from the returns queue to review it.',
        ),
      );
    }
    return ScreenFrame(
      header: Container(
        width: double.infinity,
        color: AppColors.header,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleIconButton(
                  icon: const AppIcon(AppIcons.arrowLeft, size: 20),
                  label: 'Back',
                  onTap: state.back,
                  background: Colors.white.withValues(alpha: 0.08),
                  foreground: Colors.white,
                  border: Colors.white.withValues(alpha: 0.25),
                ),
                const SizedBox(width: 14),
                Text(
                  item.id,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.3,
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              item.serial,
              style: monoStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${item.modelLabel ?? "—"}\n${item.saleSummary}',
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.78),
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const EyebrowLabel('Reported fault'),
                          const SizedBox(height: 7),
                          Text(
                            item.reason,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textPrimary,
                              height: 1.5,
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 14),
                            child: Divider(height: 1),
                          ),
                          _kv('Returned by', item.dealerLine),
                          const SizedBox(height: 9),
                          _kv('Under distributor', item.distributorLine),
                          const SizedBox(height: 9),
                          _kv('Farmer', item.farmerLine),
                          if (item.replacementSerial != null) ...[
                            const SizedBox(height: 9),
                            _kv(
                              'Replaced with',
                              item.replacementSerial!,
                              mono: true,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (item.evidencePath != null) ...[
                      const SizedBox(height: 12),
                      InvoiceImageCard(
                        title: 'Photo of faulty units',
                        invoicePath: 'upload:${item.evidencePath}',
                        loadImage: state.loadInvoiceImage,
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (item.invoicePath == null || item.invoicePath!.isEmpty)
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const EyebrowLabel('Original invoice'),
                            const SizedBox(height: 10),
                            Container(
                              height: 120,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF2F0F4),
                                borderRadius: BorderRadius.circular(
                                  AppRadii.sm,
                                ),
                              ),
                              child: Text(
                                'no invoice on file',
                                style: monoStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFF8B8B8B),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      InvoiceImageCard(
                        title: 'Original invoice',
                        invoicePath: 'upload:${item.invoicePath}',
                        loadImage: state.loadInvoiceImage,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kv(String k, String v, {bool mono = false}) {
    return KeyValueRow(
      label: k,
      value: v,
      mono: mono,
      valueWeight: FontWeight.w600,
    );
  }
}
