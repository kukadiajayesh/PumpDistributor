import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/inputs.dart';

class DealerLookupScreen extends StatefulWidget {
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
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppColors.forest,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DEALER',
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
                const SizedBox(height: 6),
                Text(
                  'A farmer walks in with a pump. Type the serial to see if it is still covered.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.78),
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: PlainField(
                          controller: _lookup,
                          placeholder: '06260014',
                          mono: true,
                          height: 56,
                          fontSize: 20,
                          keyboardType: TextInputType.number,
                          onChanged: s.setLookup,
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 64,
                        height: 56,
                        child: Material(
                          color: AppColors.forest,
                          borderRadius: BorderRadius.circular(AppRadii.sm),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(AppRadii.sm),
                            onTap: s.doLookup,
                            child: const AppIcon(
                              AppIcons.search,
                              size: 22,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (s.lookupFound) ...[
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AppColors.green.withValues(alpha: 0.12),
                        border: Border.all(
                          color: AppColors.green.withValues(alpha: 0.3),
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
                                decoration: const BoxDecoration(
                                  color: AppColors.green,
                                  shape: BoxShape.circle,
                                ),
                                child: const AppIcon(
                                  AppIcons.check,
                                  size: 18,
                                  strokeWidth: 2.4,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const EyebrowLabel(
                                      'Covered',
                                      color: AppColors.greenDark,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${s.trace!.daysRemaining} days remaining',
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.greenDark,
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
                              color: AppColors.green.withValues(alpha: 0.25),
                            ),
                          ),
                          _kv(
                            'Farmer',
                            '${s.trace!.sale!.farmerName} · '
                                '${s.trace!.sale!.farmerMobile}',
                          ),
                          const SizedBox(height: 8),
                          _kv(
                            'Sold by',
                            '${s.trace!.sale!.dealerName ?? s.orgId} · you',
                          ),
                          const SizedBox(height: 8),
                          _kv(
                            'Cover',
                            '${s.trace!.sale!.warrantyMonths} months · '
                                'to ${s.trace!.sale!.warrantyEndLabel}',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: PrimaryPillButton(
                            label: 'Replace this unit',
                            height: 50,
                            onPressed: () => s.startReplace(s.trace!.serial),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          height: 50,
                          child: OutlinedButton(
                            onPressed: () => s.openSale(s.trace!.sale!),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: AppColors.goldFill,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                              ),
                              side: const BorderSide(color: AppColors.border),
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
                  ],
                  if (s.lookupMissing) ...[
                    const SizedBox(height: 20),
                    Container(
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
                          const Text(
                            'This serial has no sale record under your shop — it may have been sold by another dealer, or the digits are wrong.',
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
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kv(String k, String v) {
    return KeyValueRow(
      label: k,
      value: v,
      labelColor: const Color(0xFF3F6B52),
      valueColor: AppColors.greenDark,
    );
  }
}
