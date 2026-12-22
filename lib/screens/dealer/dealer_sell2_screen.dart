import 'package:flutter/material.dart';
import '../../util/dates.dart';
import '../../data/india_places.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../widgets/place_picker.dart';
import '../../theme/app_motion.dart';

class DealerSell2Screen extends StatefulWidget with PinnedHeaderScreen {
  const DealerSell2Screen({super.key, required this.state});
  final AppState state;

  @override
  State<DealerSell2Screen> createState() => _DealerSell2ScreenState();
}

class _DealerSell2ScreenState extends State<DealerSell2Screen> {
  late final TextEditingController _name, _mobile;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.state.sName);
    _mobile = TextEditingController(text: widget.state.sMobile);
  }

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return ScreenFrame(
      background: Colors.white,
      header: BackTitleBar(
        title: 'Farmer & warranty',
        subtitle: 'STEP 2 OF 3 · ${s.sSerialShown}',
        onBack: s.back,
      ),
      body: Column(
        children: [
          const StepProgressBar(fraction: 0.66),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LabeledField(
                    label: 'Farmer name',
                    controller: _name,
                    placeholder: 'Ramesh Patil',
                    error: s.sNameError,
                    onChanged: s.setSName,
                  ),
                  const SizedBox(height: 16),
                  LabeledField(
                    label: 'Mobile number',
                    controller: _mobile,
                    placeholder: '98604 22317',
                    keyboardType: TextInputType.number,
                    error: s.sMobileError,
                    onChanged: s.setSMobile,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: PlacePickerField(
                          label: 'State',
                          value: s.sState,
                          placeholder: 'Pick state',
                          options: indiaStates,
                          onSelected: s.setSState,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: PlacePickerField(
                          label: 'City',
                          value: s.sCity,
                          placeholder: s.sState.isEmpty
                              ? 'Pick state first'
                              : 'Pick city',
                          enabled: s.sState.isNotEmpty,
                          options:
                              indiaCitiesByState[s.sState] ?? const <String>[],
                          allowCustom: true,
                          onSelected: s.setSCity,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const EyebrowLabel('Warranty period'),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      for (final months in [3, 6, 9, 12]) ...[
                        Expanded(
                          child: _WarrantyOption(
                            months: months,
                            selected: s.sWarranty == months,
                            onTap: () => s.setSWarranty(months),
                          ),
                        ),
                        if (months != 12) const SizedBox(width: 10),
                      ],
                    ],
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.pageBackground,
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Warranty starts',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            // The sale is dated today, same as the end date
                            // below is counted from.
                            Text(
                              formatLongDate(DateTime.now()),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Warranty ends',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            Text(
                              s.sEnd,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.forest,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Pinned to the bottom rather than sitting at the end of the
          // scroll: the warranty summary card can push the button off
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
                if (s.sErr.isNotEmpty) ...[
                  ErrorBanner(message: s.sErr),
                  const SizedBox(height: 12),
                ],
                PrimaryPillButton(label: 'Continue', onPressed: s.toSell3),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WarrantyOption extends StatelessWidget {
  const _WarrantyOption({
    required this.months,
    required this.selected,
    required this.onTap,
  });
  final int months;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.forest : const Color(0xFF8A8A8A);
    return Material(
      color: selected
          ? AppColors.gold.withValues(alpha: 0.08)
          : AppColors.fieldFill,
      borderRadius: BorderRadius.circular(AppRadii.sm),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.sm),
        onTap: onTap,
        child: Container(
          // Grows with the phone's text size instead of overflowing.
          constraints: const BoxConstraints(minHeight: 74),
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            border: Border.all(
              color: selected ? AppColors.gold : AppColors.border,
            ),
            borderRadius: BorderRadius.circular(AppRadii.sm),
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$months',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'MONTHS',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
