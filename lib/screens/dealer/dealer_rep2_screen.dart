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
                  if (!s.rNewFound) ...[
                    const SizedBox(height: 16),
                    _StockPicker(
                      state: s,
                      onPick: (serial) {
                        _newSerial.text = serial;
                        s.setRNew(serial);
                        FocusScope.of(context).unfocus();
                      },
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
                  // Live only once the serial is confirmed in this shop's
                  // stock, so an unchecked one never reaches the server.
                  onPressed: s.replacing || !s.rNewFound ? null : s.doReplace,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Units in the dealer's stock to pick a replacement from. The list narrows as
/// the serial is typed, so a long stock list stays usable; units of the same
/// product type as the faulty one come first.
class _StockPicker extends StatelessWidget {
  const _StockPicker({required this.state, required this.onPick});

  final AppState state;
  final ValueChanged<String> onPick;

  static const _shown = 30;

  @override
  Widget build(BuildContext context) {
    final query = state.rNew.trim();
    final faultyModel = state.rTrace?.pump?.modelLabel;
    final options =
        state.replacementOptions
            .where((u) => u.serial != state.rSerial)
            .where((u) => query.isEmpty || u.serial.contains(query))
            .toList()
          ..sort((a, b) {
            final aSame = faultyModel != null && a.note.startsWith(faultyModel);
            final bSame = faultyModel != null && b.note.startsWith(faultyModel);
            if (aSame != bSame) return aSame ? -1 : 1;
            final byModel = _modelOf(a.note).compareTo(_modelOf(b.note));
            return byModel != 0 ? byModel : a.serial.compareTo(b.serial);
          });

    if (state.replacementOptions.isEmpty) {
      return const Text(
        'No units in your stock to swap in. Ask your distributor for stock.',
        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
      );
    }

    // Every matching unit of each type, not just the ones listed below.
    final totals = {
      for (final (model, units) in _groupByModel(options)) model: units.length,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EyebrowLabel(
          query.isEmpty
              ? 'Or pick from your stock'
              : '${options.length} matching ${options.length == 1 ? 'unit' : 'units'}',
        ),
        const SizedBox(height: 8),
        if (options.isEmpty)
          const Text(
            'No unit in your stock matches those digits.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          )
        else
          // Grouped by product type; the faulty unit's own type comes first.
          for (final group in _groupByModel(options.take(_shown))) ...[
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 8),
              child: Text(
                '${group.$1} · ${totals[group.$1]}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: faultyModel != null && group.$1.startsWith(faultyModel)
                      ? AppColors.greenDark
                      : AppColors.textSecondary,
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(AppRadii.sm),
              ),
              child: Column(
                children: [
                  for (final (i, unit) in group.$2.indexed) ...[
                    if (i > 0)
                      const Divider(height: 1, color: AppColors.divider),
                    InkWell(
                      onTap: () => onPick(unit.serial),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            unit.serial,
                            style: monoStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        if (options.length > _shown) ...[
          const SizedBox(height: 6),
          Text(
            '+ ${options.length - _shown} more — type more digits to narrow',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.gold,
            ),
          ),
        ],
      ],
    );
  }

  /// The product-type part of a stock note ("V4 · 1.5 HP · 12 stage · batch").
  static String _modelOf(String note) {
    final parts = note.split(' · ');
    return parts.take(parts.length > 1 ? parts.length - 1 : 1).join(' · ');
  }

  static List<(String, List<dynamic>)> _groupByModel(Iterable<dynamic> units) {
    final groups = <String, List<dynamic>>{};
    for (final u in units) {
      groups.putIfAbsent(_modelOf(u.note as String), () => []).add(u);
    }
    return [for (final e in groups.entries) (e.key, e.value)];
  }
}
