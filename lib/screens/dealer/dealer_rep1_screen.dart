import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../theme/app_motion.dart';

class DealerRep1Screen extends StatefulWidget with PinnedHeaderScreen {
  const DealerRep1Screen({super.key, required this.state});
  final AppState state;

  @override
  State<DealerRep1Screen> createState() => _DealerRep1ScreenState();
}

class _DealerRep1ScreenState extends State<DealerRep1Screen> {
  late final TextEditingController _serial, _reason;

  @override
  void initState() {
    super.initState();
    _serial = TextEditingController(text: widget.state.rSerial);
    _reason = TextEditingController(text: widget.state.rReason);
  }

  @override
  void dispose() {
    _serial.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return ScreenFrame(
      background: Colors.white,
      header: BackTitleBar(
        title: 'Instant replacement',
        subtitle: 'STEP 1 · DAMAGED UNIT',
        onBack: s.back,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const EyebrowLabel('Damaged serial number'),
                  const SizedBox(height: 9),
                  PlainField(
                    controller: _serial,
                    placeholder: '06251884',
                    mono: true,
                    height: 60,
                    fontSize: 24,
                    error: s.rMissing,
                    keyboardType: TextInputType.number,
                    onChanged: s.setRSerial,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.rChecking
                        ? 'Checking the sale record…'
                        : 'Must be a unit you sold and still under warranty.',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  if (s.rFound) ...[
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
                          const EyebrowLabel('Original sale'),
                          const SizedBox(height: 9),
                          _kv('Farmer', s.rTrace!.sale!.farmerName),
                          const SizedBox(height: 8),
                          _kv('Sold on', s.rTrace!.sale!.soldOnLabel),
                          const SizedBox(height: 8),
                          _kv(
                            'Warranty ends',
                            s.rTrace!.sale!.warrantyEndLabel,
                            valueColor: AppColors.forest,
                          ),
                          const SizedBox(height: 8),
                          _kv(
                            'Days left',
                            '${s.rTrace!.daysRemaining} days',
                            valueColor: AppColors.green,
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (s.rMissing) ...[
                    const SizedBox(height: 16),
                    const ErrorBanner(
                      message:
                          'No sale found for this serial under your shop. Only the selling dealer can replace a unit.',
                    ),
                  ],
                  const SizedBox(height: 16),
                  LabeledField(
                    label: 'What failed?',
                    controller: _reason,
                    placeholder: 'Motor winding burnt',
                    maxLines: 3,
                    onChanged: s.setRReason,
                  ),
                  const SizedBox(height: 16),
                  const InfoCard(
                    background: Color(0x148F6415),
                    textColor: AppColors.forestOnTint,
                    body:
                        'No photo needed. Once you confirm the swap, the faulty unit goes back to your distributor automatically.',
                  ),
                ],
              ),
            ),
          ),
          // Pinned to the bottom rather than sitting at the end of the
          // scroll: the original-sale card can push the button off screen.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: PrimaryPillButton(
              label: 'Pick replacement',
              background: s.rFound ? AppColors.forest : const Color(0xFFC4C4C4),
              onPressed: s.rFound ? s.toRep2 : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _kv(String k, String v, {Color valueColor = AppColors.textPrimary}) {
    return KeyValueRow(
      label: k,
      value: v,
      fontSize: 13,
      valueColor: valueColor,
    );
  }
}
