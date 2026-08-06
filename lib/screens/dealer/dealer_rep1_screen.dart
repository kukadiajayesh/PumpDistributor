import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';

class DealerRep1Screen extends StatefulWidget {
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
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          BackTitleBar(
            title: 'Instant replacement',
            subtitle: 'STEP 1 · DAMAGED UNIT',
            onBack: () => s.go('lDash'),
          ),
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
                            valueColor: AppColors.navy,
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
                    background: Color(0x140071D3),
                    textColor: Color(0xFF0A4F8F),
                    body:
                        'No photo needed for a swap — evidence is only required when you escalate a unit to Admin.',
                  ),
                  const SizedBox(height: 20),
                  PrimaryPillButton(
                    label: 'Pick replacement',
                    background: s.rFound
                        ? AppColors.navy
                        : const Color(0xFFC4C4C4),
                    onPressed: s.rFound ? s.toRep2 : null,
                  ),
                ],
              ),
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
