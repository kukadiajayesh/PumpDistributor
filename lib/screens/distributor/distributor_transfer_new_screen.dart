import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../widgets/radio_option_tile.dart';

class DistributorTransferNewScreen extends StatefulWidget {
  const DistributorTransferNewScreen({super.key, required this.state});
  final AppState state;

  @override
  State<DistributorTransferNewScreen> createState() =>
      _DistributorTransferNewScreenState();
}

class _DistributorTransferNewScreenState
    extends State<DistributorTransferNewScreen> {
  late final TextEditingController _start, _end;

  @override
  void initState() {
    super.initState();
    _start = TextEditingController(text: widget.state.dtStart);
    _end = TextEditingController(text: widget.state.dtEnd);
  }

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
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
            title: 'Send stock to dealer',
            onBack: () => s.go('dDash'),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const EyebrowLabel('Dealer'),
                  const SizedBox(height: 9),
                  for (final d in s.dealers.take(3)) ...[
                    RadioOptionTile(
                      title: d.name,
                      subtitle: '${d.place} · ${d.stockCount} in stock',
                      selected: s.dtTo == d.id,
                      onTap: () => s.setDtTo(d.id),
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const EyebrowLabel('Serial range'),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          // Shows the block the dealer can actually draw from,
                          // so the range hint matches real holdings.
                          s.stockRanges.isEmpty
                              ? 'No stock available'
                              : 'Available ${s.stockRanges.first.rangeLabel}',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.cerulean,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  PlainField(
                    controller: _start,
                    placeholder: 'From 06260001',
                    mono: true,
                    height: 52,
                    fontSize: 17,
                    error: s.dtErr.isNotEmpty,
                    keyboardType: TextInputType.number,
                    onChanged: s.setDtStart,
                  ),
                  const SizedBox(height: 8),
                  PlainField(
                    controller: _end,
                    placeholder: 'To 06260050',
                    mono: true,
                    height: 52,
                    fontSize: 17,
                    error: s.dtErr.isNotEmpty,
                    keyboardType: TextInputType.number,
                    onChanged: s.setDtEnd,
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.pageBackground,
                      borderRadius: BorderRadius.circular(AppRadii.sm),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Units to send',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          s.dtCount,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (s.dtErr.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    ErrorBanner(message: s.dtErr),
                  ],
                  const SizedBox(height: 20),
                  PrimaryPillButton(
                    label: s.creatingTransfer ? 'Sending…' : 'Send stock',
                    loading: s.creatingTransfer,
                    onPressed: s.creatingTransfer ? null : s.createDealerTransfer,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
