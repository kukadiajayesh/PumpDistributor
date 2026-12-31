import 'package:flutter/material.dart';
import '../../models/organization.dart';
import '../../models/trace.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/upload_toggle.dart';
import '../../theme/app_motion.dart';

class DealerSaleDetailScreen extends StatelessWidget with PinnedHeaderScreen {
  const DealerSaleDetailScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final sale = state.selectedSale;
    if (sale == null) {
      return const ScreenFrame(
        body: EmptyState(
          icon: AppIcons.receipt,
          title: 'No sale selected',
          body: 'Pick a sale from the list to see its warranty card.',
        ),
      );
    }
    final active = sale.warrantyActive;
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
                  'Sale · ${sale.id}',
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
              sale.serial,
              style: monoStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Sold by ${sale.dealerName ?? sale.dealerOrgId}',
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.78),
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
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: (active ? AppColors.green : AppColors.orange)
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadii.md),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: active
                                  ? AppColors.green
                                  : AppColors.orange,
                              shape: BoxShape.circle,
                            ),
                            child: const AppIcon(
                              AppIcons.check,
                              size: 16,
                              strokeWidth: 2.4,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                EyebrowLabel(
                                  active
                                      ? 'Warranty active'
                                      : 'Warranty expired',
                                  color: active
                                      ? AppColors.greenDark
                                      : AppColors.orangeDark,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${sale.warrantyMonths} months · '
                                  '${active ? 'ends' : 'ended'} ${sale.warrantyEndLabel}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: active
                                        ? AppColors.greenDark
                                        : AppColors.orangeDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const EyebrowLabel('Farmer'),
                          const SizedBox(height: 9),
                          _kv('Name', sale.farmerName),
                          const SizedBox(height: 8),
                          _kv('Mobile', sale.farmerMobile),
                          if (sale.placeLabel != null) ...[
                            const SizedBox(height: 8),
                            _kv('Place', sale.placeLabel!),
                          ],
                          const SizedBox(height: 8),
                          _kv('Sold on', sale.soldOnLabel),
                          if (sale.submittedLabel != null) ...[
                            const SizedBox(height: 8),
                            _kv('Submitted', sale.submittedLabel!),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (sale.invoicePath == null || sale.invoicePath!.isEmpty)
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const EyebrowLabel('Invoice'),
                            const SizedBox(height: 10),
                            Container(
                              height: 130,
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
                      // Sale invoices live in the shared uploads bucket.
                      InvoiceImageCard(
                        title: 'Invoice',
                        invoicePath: 'upload:${sale.invoicePath}',
                        loadImage: state.loadInvoiceImage,
                      ),
                    const SizedBox(height: 14),
                    // The faulty unit goes to the distributor with the swap,
                    // so there is nothing separate to escalate. Only offered
                    // while cover lasts: past the end date the replace flow
                    // would just refuse the serial with a misleading message.
                    // Admin opens this screen too, and only the dealer that
                    // sold a unit can swap it.
                    if (active &&
                        state.orgRole == OrgRole.dealer &&
                        sale.dealerOrgId == state.orgId)
                      _ReplaceAction(
                        // Asked again once a swap moves the sale to a new
                        // serial.
                        key: ValueKey(sale.serial),
                        state: state,
                        serial: sale.serial,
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

  Widget _kv(String k, String v) {
    return KeyValueRow(label: k, value: v, fontSize: 13);
  }
}

/// "Replace unit", or a note in its place when this sale has had its one
/// replacement. The sale itself does not say, so the serial is looked up.
class _ReplaceAction extends StatefulWidget {
  const _ReplaceAction({super.key, required this.state, required this.serial});
  final AppState state;
  final String serial;

  @override
  State<_ReplaceAction> createState() => _ReplaceActionState();
}

class _ReplaceActionState extends State<_ReplaceAction> {
  SerialTrace? _trace;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    SerialTrace? trace;
    try {
      trace = await widget.state.repository.traceSerial(widget.serial);
    } catch (_) {
      // Offline, for one. The button shows, and the replace screen looks the
      // serial up again before letting anyone go on.
    }
    if (!mounted) return;
    setState(() {
      _trace = trace;
      _checking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Nothing until it is known, so the button never shows and then vanishes.
    if (_checking) return const SizedBox(height: 50);
    final trace = _trace;
    if (trace != null && trace.isReplacement) {
      return InfoCard(
        background: Colors.white,
        title: 'Already replaced once',
        body:
            'This unit was given in place of ${trace.replacedFrom}. A sale '
            'can be replaced only once, so it cannot be replaced again.',
      );
    }
    return OutlinePillButton(
      label: 'Replace unit',
      background: AppColors.goldFill,
      height: 50,
      onPressed: () => widget.state.startReplace(widget.serial),
    );
  }
}
