import 'package:flutter/material.dart';
import '../../widgets/bottom_nav.dart' show kNavNotchDepth;
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../admin/admin_transfers_screen.dart' show TransferCard;

class DistributorSalesScreen extends StatefulWidget with PinnedHeaderScreen {
  const DistributorSalesScreen({super.key, required this.state});
  final AppState state;

  @override
  State<DistributorSalesScreen> createState() => _DistributorSalesScreenState();
}

class _DistributorSalesScreenState extends State<DistributorSalesScreen> {
  late final TextEditingController _q;

  @override
  void initState() {
    super.initState();
    _q = TextEditingController(text: widget.state.q);
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return ScreenFrame(
      header: const BrandHeader(
        eyebrow: 'Distributor',
        title: 'Sales to dealers',
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Text(
              'Stock you have sent to your dealers.',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: SearchField(
              controller: _q,
              placeholder: 'Search dealer, serial or transfer',
              onChanged: s.setQ,
            ),
          ),
          Expanded(
            child: Builder(
              builder: (context) {
                final list = s.dealerTransfersFiltered;
                if (list.isEmpty) {
                  final narrowed = s.q.isNotEmpty;
                  return EmptyState(
                    icon: narrowed ? AppIcons.search : AppIcons.receipt,
                    title: narrowed ? 'No matches' : 'No sales yet',
                    body: narrowed
                        ? 'Nothing matches “${s.q}”.'
                        : 'Stock you send to dealers will appear here.',
                  );
                }
                return ListView(
                  padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + kNavNotchDepth),
                  children: [
                    for (final (i, t) in list.indexed) ...[
                      EntranceIn(
                        key: ValueKey(t.id),
                        index: i,
                        child: TransferCard(
                          transfer: t,
                          onTap: () => s.openDealerTransfer(t),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
