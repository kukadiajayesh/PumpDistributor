import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';

class DealerSell1Screen extends StatefulWidget with PinnedHeaderScreen {
  const DealerSell1Screen({super.key, required this.state});
  final AppState state;

  @override
  State<DealerSell1Screen> createState() => _DealerSell1ScreenState();
}

class _DealerSell1ScreenState extends State<DealerSell1Screen> {
  late final TextEditingController _serial;

  @override
  void initState() {
    super.initState();
    _serial = TextEditingController(text: widget.state.sSerial);
  }

  @override
  void didUpdateWidget(covariant DealerSell1Screen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_serial.text != widget.state.sSerial) {
      _serial.text = widget.state.sSerial;
    }
  }

  @override
  void dispose() {
    _serial.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final typed = s.sSerial.trim();
    final matches = s.stockSerialMatches;
    return ScreenFrame(
      background: Colors.white,
      header: BackTitleBar(
        title: 'Record a sale',
        subtitle: 'STEP 1 OF 3 · PUMP',
        onBack: s.back,
      ),
      body: Column(
        children: [
          const StepProgressBar(fraction: 0.33),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const EyebrowLabel('Serial number'),
                  const SizedBox(height: 9),
                  PlainField(
                    controller: _serial,
                    placeholder: '06260101',
                    mono: true,
                    height: 60,
                    fontSize: 24,
                    error: s.sBad,
                    keyboardType: TextInputType.number,
                    onChanged: s.setSSerial,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Type the 8 digits stamped on the pump nameplate.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  // The verdict on the typed serial lands a moment after the
                  // eighth digit, so it fades in rather than snapping into the
                  // space under the field.
                  if (s.sIn) ...[
                    const SizedBox(height: 16),
                    EntranceIn(
                      key: ValueKey('ok-${s.sSerial}'),
                      offset: 10,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.green.withValues(alpha: 0.10),
                          border: Border.all(
                            color: AppColors.green.withValues(alpha: 0.35),
                          ),
                          borderRadius: BorderRadius.circular(AppRadii.md),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 20,
                                  height: 20,
                                  decoration: const BoxDecoration(
                                    color: AppColors.green,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const AppIcon(
                                    AppIcons.check,
                                    size: 12,
                                    strokeWidth: 2.4,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    'In your stock · not yet sold',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.greenDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Divider(
                                height: 1,
                                color: AppColors.green.withValues(alpha: 0.25),
                              ),
                            ),
                            _kv('Model', s.sModelLabel),
                            const SizedBox(height: 7),
                            _kv('Batch', s.sBatchLabel),
                            const SizedBox(height: 7),
                            _kv('Received', s.sReceivedLabel),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (s.sBad) ...[
                    const SizedBox(height: 16),
                    ErrorBanner(message: s.sMsg),
                  ] else if (s.sCheckErr.isNotEmpty) ...[
                    // Otherwise a failed check just leaves Continue grey with
                    // nothing saying why.
                    const SizedBox(height: 16),
                    ErrorBanner(message: s.sCheckErr),
                  ],
                  const SizedBox(height: 16),
                  if (typed.isEmpty || s.stockSerials.isEmpty) ...[
                    const EyebrowLabel('Or pick from your stock'),
                    const SizedBox(height: 9),
                    if (s.stockSerials.isEmpty)
                      Text(
                        s.loadingStock
                            ? 'Loading your stock…'
                            : 'You have no serials in stock to sell.',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                    // Grouped by product type so a dealer picks the right
                    // model.
                    for (final group in s.stockByModel)
                      if (group.serials.isNotEmpty)
                        // All of this type in stock, not just the few offered
                        // as chips below.
                        ..._chips(
                          s,
                          title: '${group.label} · ${group.count}',
                          serials: group.serials,
                          more: group.count - group.serials.length,
                          moreHint: 'type the serial above',
                        ),
                  ] else if (matches.total > 0)
                    ..._chips(
                      s,
                      title: 'Matching in your stock · ${matches.total}',
                      serials: matches.serials,
                      more: matches.total - matches.serials.length,
                      moreHint: 'keep typing to narrow it down',
                    )
                  else if (typed.length < 8)
                    const Text(
                      'No unit in your stock matches those digits.',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                ],
              ),
            ),
          ),
          // Pinned to the bottom rather than sitting at the end of the
          // scroll: a full stock list can push the button off screen.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: PrimaryPillButton(
              label: s.checkingSerial ? 'Checking…' : 'Continue',
              background: s.sIn ? AppColors.forest : const Color(0xFFC4C4C4),
              // Enabled only once the backend confirms the serial is in
              // this dealer's stock.
              onPressed: s.sIn ? s.toSell2 : null,
            ),
          ),
        ],
      ),
    );
  }

  /// A heading, its serials to pick from, and how many are not shown.
  List<Widget> _chips(
    AppState s, {
    required String title,
    required List<String> serials,
    required int more,
    required String moreHint,
  }) => [
    Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.textSecondary,
        ),
      ),
    ),
    Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        for (final serial in serials)
          SerialChip(
            text: serial,
            onTap: () => s.pickStockSerial(serial),
            background: s.sSerial == serial
                ? AppColors.forest
                : AppColors.pageBackground,
            foreground: s.sSerial == serial
                ? Colors.white
                : AppColors.textPrimary,
            borderColor: s.sSerial == serial
                ? AppColors.forest
                : const Color(0xFFE7E5EB),
          ),
      ],
    ),
    if (more > 0)
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          '+ $more more · $moreHint',
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ),
  ];

  Widget _kv(String k, String v) {
    return KeyValueRow(label: k, value: v, valueWeight: FontWeight.w600);
  }
}
