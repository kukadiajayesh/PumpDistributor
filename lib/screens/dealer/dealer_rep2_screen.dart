import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../theme/app_motion.dart';

class DealerRep2Screen extends StatefulWidget with PinnedHeaderScreen {
  const DealerRep2Screen({super.key, required this.state});
  final AppState state;

  @override
  State<DealerRep2Screen> createState() => _DealerRep2ScreenState();
}

class _DealerRep2ScreenState extends State<DealerRep2Screen> {
  late final TextEditingController _newSerial;

  @override
  void initState() {
    super.initState();
    _newSerial = TextEditingController(text: widget.state.rNew);
  }

  @override
  void dispose() {
    _newSerial.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return ScreenFrame(
      background: Colors.white,
      header: BackTitleBar(
        title: 'Pick replacement',
        subtitle: 'STEP 2 · FROM YOUR OWN STOCK',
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
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.pageBackground,
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                    child: Row(
                      children: [
                        Text(
                          s.rSerialShown,
                          style: monoStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.red,
                          ).copyWith(decoration: TextDecoration.lineThrough),
                        ),
                        const Expanded(
                          child: Center(
                            child: AppIcon(
                              AppIcons.arrowRight,
                              size: 18,
                              color: AppColors.iconMuted,
                            ),
                          ),
                        ),
                        Text(
                          s.rNewShown,
                          style: monoStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.green,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  EyebrowLabel(
                    'Replacement serial number · ${s.stockCount} in stock',
                  ),
                  const SizedBox(height: 9),
                  PlainField(
                    controller: _newSerial,
                    placeholder: '06260145',
                    mono: true,
                    height: 60,
                    fontSize: 24,
                    error: s.rNewMissing,
                    keyboardType: TextInputType.number,
                    onChanged: s.setRNew,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.rNewChecking
                        ? 'Checking your stock…'
                        : 'Must be a unit currently in your stock, not the one being swapped out.',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  if (s.rNewMissing) ...[
                    const SizedBox(height: 16),
                    const ErrorBanner(
                      message:
                          'That serial is not in your stock. Enter a unit you currently hold to swap in.',
                    ),
                  ],
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.green.withValues(alpha: 0.10),
                      border: Border.all(
                        color: AppColors.green.withValues(alpha: 0.3),
                      ),
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const EyebrowLabel(
                          'Warranty carried over',
                          color: AppColors.greenDark,
                        ),
                        const SizedBox(height: 6),
                        Text.rich(
                          TextSpan(
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.greenDark,
                              height: 1.5,
                            ),
                            children: [
                              const TextSpan(
                                text:
                                    'The new unit keeps the original end date — ',
                              ),
                              TextSpan(
                                text: s.rWarrantyEndShown,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const TextSpan(
                                text: '. No new warranty period starts.',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Pinned to the bottom rather than sitting at the end of the
          // scroll: the warranty-carryover card can push the button off
          // screen.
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
                if (s.rErr.isNotEmpty) ...[
                  ErrorBanner(message: s.rErr),
                  const SizedBox(height: 12),
                ],
                PrimaryPillButton(
                  label: s.replacing ? 'Swapping…' : 'Confirm swap',
                  loading: s.replacing,
                  onPressed: s.replacing ? null : s.doReplace,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
