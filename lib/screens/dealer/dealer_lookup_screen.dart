import 'package:flutter/material.dart';
import '../../widgets/bottom_nav.dart' show kNavNotchDepth;
import '../../models/organization.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/inputs.dart';
import '../../widgets/replacement_link.dart';

/// Warranty check by serial. Dealers can start a replacement from it;
/// distributors (and anyone else) see the same cover details read-only.
class DealerLookupScreen extends StatefulWidget with PinnedHeaderScreen {
  const DealerLookupScreen({super.key, required this.state});
  final AppState state;

  @override
  State<DealerLookupScreen> createState() => _DealerLookupScreenState();
}

class _DealerLookupScreenState extends State<DealerLookupScreen> {
  late final TextEditingController _lookup;

  @override
  void initState() {
    super.initState();
    _lookup = TextEditingController(text: widget.state.lookup);
  }

  @override
  void dispose() {
    _lookup.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final isDealer = s.orgRole == OrgRole.dealer;
    final trace = s.trace;
    // Only the selling dealer swaps a unit, only while cover lasts, and never
    // a unit that has already been swapped out or is itself a replacement:
    // a sale gets one.
    final canReplace =
        isDealer &&
        trace != null &&
        trace.warrantyActive &&
        !trace.isReplaced &&
        !trace.isReplacement;
    final soldByMe = trace?.sale != null && trace!.soldBy(s.orgId);
    // A swapped-out unit still points at the sale it handed on, but the cover
    // itself now belongs to the new unit.
    final covered = trace != null && trace.warrantyActive && !trace.isReplaced;
    final coverColor = covered ? AppColors.green : AppColors.orange;
    final coverAccent = covered ? AppColors.greenDark : AppColors.orangeDark;
    return ScreenFrame(
      header: Container(
        width: double.infinity,
        color: AppColors.header,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Tab switches clear the back stack, so back lands on the
                // role's dashboard whichever way the user got here.
                CircleIconButton(
                  icon: const AppIcon(AppIcons.arrowLeft, size: 20),
                  label: 'Back',
                  onTap: s.back,
                  background: Colors.white.withValues(alpha: 0.08),
                  foreground: Colors.white,
                  border: Colors.white.withValues(alpha: 0.25),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isDealer ? 'DEALER' : 'DISTRIBUTOR',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.3,
                          color: Colors.white.withValues(alpha: 0.7),
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Warranty check',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              isDealer
                  ? 'A farmer walks in with a pump. Type the serial to see if it is still covered.'
                  : 'Type a serial to see its warranty — sold by any of your dealers.',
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
              padding: EdgeInsets.all(20).copyWith(bottom: 20 + kNavNotchDepth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SerialLookupField(
                    controller: _lookup,
                    height: 56,
                    fontSize: 20,
                    onChanged: s.setLookup,
                    onSearch: s.doLookup,
                  ),
                  // The verdict on a warranty check is what the dealer is
                  // standing there waiting for, so it arrives rather than
                  // appears. Keyed on the serial so a second check plays again.
                  if (s.lookupFound && trace != null) ...[
                    const SizedBox(height: 20),
                    ReplacementLinkNote(
                      trace: trace,
                      onCheckSerial: (serial) {
                        _lookup.text = serial;
                        s.setLookup(serial);
                        s.doLookup();
                      },
                    ),
                    EntranceIn(
                      key: ValueKey('covered-${s.trace!.serial}'),
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: coverColor.withValues(alpha: 0.12),
                          border: Border.all(
                            color: coverColor.withValues(alpha: 0.3),
                          ),
                          borderRadius: BorderRadius.circular(AppRadii.md),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: coverColor,
                                    shape: BoxShape.circle,
                                  ),
                                  child: AppIcon(
                                    covered ? AppIcons.check : AppIcons.ban,
                                    size: 18,
                                    strokeWidth: 2.4,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      EyebrowLabel(
                                        covered
                                            ? 'Covered'
                                            : trace.isReplaced
                                            ? 'Not covered'
                                            : 'Warranty expired',
                                        color: coverAccent,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        covered
                                            ? '${s.trace!.daysRemaining} days remaining'
                                            : trace.isReplaced
                                            ? 'Cover moved to the new unit'
                                            : 'Ended ${s.trace!.sale!.warrantyEndLabel}',
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w700,
                                          color: coverAccent,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Divider(
                                height: 1,
                                color: coverColor.withValues(alpha: 0.25),
                              ),
                            ),
                            _kv(
                              covered,
                              'Farmer',
                              '${s.trace!.sale!.farmerName} · '
                                  '${s.trace!.sale!.farmerMobile}',
                            ),
                            const SizedBox(height: 8),
                            _kv(
                              covered,
                              'Sold by',
                              soldByMe
                                  ? '${s.trace!.sale!.dealerName ?? s.orgId} · you'
                                  : s.trace!.sale!.dealerName ??
                                        s.trace!.sale!.dealerOrgId,
                            ),
                            const SizedBox(height: 8),
                            _kv(
                              covered,
                              trace.isReplaced ? 'Original cover' : 'Cover',
                              '${s.trace!.sale!.warrantyMonths} months · '
                              'to ${s.trace!.sale!.warrantyEndLabel}',
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (isDealer) ...[
                      const SizedBox(height: 14),
                      EntranceIn(
                        key: ValueKey('covered-actions-${s.trace!.serial}'),
                        index: 1,
                        child: Row(
                          children: [
                            if (canReplace) ...[
                              Expanded(
                                child: PrimaryPillButton(
                                  label: 'Replace this unit',
                                  height: 50,
                                  onPressed: () =>
                                      s.startReplace(s.trace!.serial),
                                ),
                              ),
                              const SizedBox(width: 12),
                            ] else
                              const Spacer(),
                            SizedBox(
                              height: 50,
                              child: OutlinedButton(
                                onPressed: () => s.openSale(s.trace!.sale!),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: AppColors.goldFill,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                  ),
                                  side: const BorderSide(
                                    color: AppColors.border,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadii.pill,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  'Sale',
                                  style: actionLabelStyle(
                                    color: AppColors.forest,
                                    size: 11,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                  if (s.lookupMissing) ...[
                    const SizedBox(height: 20),
                    EntranceIn(
                      key: ValueKey('uncovered-${s.trace!.serial}'),
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: AppColors.red.withValues(alpha: 0.06),
                          border: Border.all(
                            color: AppColors.red.withValues(alpha: 0.28),
                          ),
                          borderRadius: BorderRadius.circular(AppRadii.md),
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.red.withValues(alpha: 0.18),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: const Text(
                                '!',
                                style: TextStyle(
                                  color: AppColors.red,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'Not covered',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.redDark,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              !s.trace!.exists
                                  ? 'No pump with this serial was found. Check the digits on the nameplate.'
                                  : !s.trace!.isSold
                                  ? 'This pump has not been sold to a farmer yet, so no warranty has started.'
                                  : 'This serial has no sale record under your shop — it may have been sold by another dealer, or the digits are wrong.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF8A3A38),
                                height: 1.55,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kv(bool covered, String k, String v) {
    return KeyValueRow(
      label: k,
      value: v,
      labelColor: covered ? AppColors.forestMuted : AppColors.textSecondary,
      valueColor: covered ? AppColors.greenDark : AppColors.orangeDark,
    );
  }
}
