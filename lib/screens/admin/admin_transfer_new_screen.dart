import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../widgets/radio_option_tile.dart';

class AdminTransferNewScreen extends StatefulWidget {
  const AdminTransferNewScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AdminTransferNewScreen> createState() => _AdminTransferNewScreenState();
}

class _AdminTransferNewScreenState extends State<AdminTransferNewScreen> {
  late final TextEditingController _start, _end;

  @override
  void initState() {
    super.initState();
    _start = TextEditingController(text: widget.state.tStart);
    _end = TextEditingController(text: widget.state.tEnd);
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
            title: 'New stock transfer',
            onBack: () => s.go('aTransfers'),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const EyebrowLabel('Send to distributor'),
                  const SizedBox(height: 9),
                  for (final d in s.distributors.take(3)) ...[
                    RadioOptionTile(
                      title: d.name,
                      subtitle: '${d.place} · ${d.stockCount} in stock',
                      selected: s.tTo == d.id,
                      onTap: () => s.setTTo(d.id),
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 10),
                  const EyebrowLabel('Serial number range'),
                  const SizedBox(height: 9),
                  PlainField(
                    controller: _start,
                    placeholder: 'From 06260001',
                    mono: true,
                    height: 52,
                    fontSize: 17,
                    error: s.tErr.isNotEmpty,
                    keyboardType: TextInputType.number,
                    onChanged: s.setTStart,
                  ),
                  const SizedBox(height: 8),
                  PlainField(
                    controller: _end,
                    placeholder: 'To 06260100',
                    mono: true,
                    height: 52,
                    fontSize: 17,
                    error: s.tErr.isNotEmpty,
                    keyboardType: TextInputType.number,
                    onChanged: s.setTEnd,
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
                          'Units in this range',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          s.tCount,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (s.tErr.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    ErrorBanner(message: s.tErr),
                  ],
                  const SizedBox(height: 16),
                  const InfoCard(
                    title: 'How ranges work',
                    body:
                        'Every serial in the range is checked against warehouse stock. Already-transferred serials are rejected before the transfer is created.',
                  ),
                  const SizedBox(height: 20),
                  PrimaryPillButton(
                    label: s.creatingTransfer ? 'Creating…' : 'Create transfer',
                    loading: s.creatingTransfer,
                    onPressed: s.creatingTransfer ? null : s.createTransfer,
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
