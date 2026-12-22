import 'package:flutter/material.dart';
import '../../models/organization.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_bits.dart';
import '../../theme/app_motion.dart';

class AdminDistributorDetailScreen extends StatelessWidget
    with PinnedHeaderScreen {
  const AdminDistributorDetailScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final org = state.selectedOrg;
    if (org == null) {
      return const ScreenFrame(
        body: EmptyState(
          icon: AppIcons.users,
          title: 'No distributor selected',
          body: 'Pick one from the distributor list to see its details.',
        ),
      );
    }
    final ranges = state.selectedOrgRanges;
    return ScreenFrame(
      header: Container(
        width: double.infinity,
        color: AppColors.header,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleIconButton(
                  icon: const AppIcon(AppIcons.arrowLeft, size: 20),
                  label: 'Back',
                  onTap: state.back,
                  background: Colors.white.withValues(alpha: 0.08),
                  foreground: Colors.white,
                  border: Colors.white.withValues(alpha: 0.25),
                ),
                const SizedBox(width: 14),
                Text(
                  'Distributor',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.3,
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              org.name,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              [
                org.org.contactLine,
                if ((org.org.gst ?? '').isNotEmpty) 'GST ${org.org.gst}',
              ].where((line) => line.isNotEmpty).join('\n'),
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.78),
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _StatBlock(
                          value: '${org.stockCount}',
                          label: 'IN STOCK',
                        ),
                        const SizedBox(width: 12),
                        _StatBlock(
                          value: '${org.dealerCount}',
                          label: 'DEALERS',
                        ),
                        const SizedBox(width: 12),
                        _StatBlock(value: '${org.soldCount}', label: 'SOLD'),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _DealersSection(
                      dealers: state.dealers
                          .where((d) => d.org.parentId == org.org.id)
                          .toList(),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Serial ranges held',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (state.orgRangesError.isNotEmpty)
                      ErrorBanner(message: state.orgRangesError)
                    else if (ranges.isEmpty && state.loadingOrgRanges)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    else if (ranges.isEmpty)
                      const EmptyState(
                        icon: AppIcons.package,
                        title: 'No unallocated serials on hand',
                        body:
                            'Serial ranges transferred to this distributor will appear here.',
                      )
                    else
                      AppCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (var i = 0; i < ranges.length; i++)
                              CardListRow(
                                showDivider: i != ranges.length - 1,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        ranges[i].rangeLabel,
                                        style: monoStyle(fontSize: 13),
                                      ),
                                    ),
                                    Text(
                                      '${ranges[i].count} units',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textSecondary,
                                      ),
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
          ),
          // Pinned to the bottom rather than sitting at the end of the scroll:
          // a distributor holding many serial ranges pushed these buttons off
          // screen, reachable only after scrolling all the way down.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: PrimaryPillButton(
                    label: 'Transfer stock',
                    height: 48,
                    onPressed: () => state.startTransferTo(org.id),
                  ),
                ),
                const SizedBox(width: 12),
                // Replaces the prototype's inert "deactivate" button: edit the
                // contact details, or delete the record when nothing
                // references it.
                Expanded(
                  child: OutlinePillButton(
                    label: 'Manage',
                    height: 48,
                    onPressed: () => state.openManage(org),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBlock extends StatelessWidget {
  const _StatBlock({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.forest,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The distributor's dealers, folded away until Admin asks for them.
class _DealersSection extends StatefulWidget {
  const _DealersSection({required this.dealers});
  final List<OrgSummary> dealers;

  @override
  State<_DealersSection> createState() => _DealersSectionState();
}

class _DealersSectionState extends State<_DealersSection> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final dealers = widget.dealers;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: dealers.isEmpty ? null : () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    dealers.isEmpty
                        ? 'No dealers yet'
                        : _open
                        ? 'Hide dealers'
                        : 'Show ${dealers.length} '
                              '${dealers.length == 1 ? 'dealer' : 'dealers'}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: dealers.isEmpty
                          ? AppColors.textSecondary
                          : AppColors.forest,
                    ),
                  ),
                ),
                if (dealers.isNotEmpty)
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(
                      Icons.expand_more,
                      size: 20,
                      color: AppColors.forest,
                    ),
                  ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0; i < dealers.length; i++)
                          CardListRow(
                            showDivider: i != dealers.length - 1,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        dealers[i].org.name,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        [
                                          dealers[i].org.id,
                                          if ((dealers[i].org.place ?? '')
                                              .isNotEmpty)
                                            dealers[i].org.place!,
                                        ].join(' · '),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${dealers[i].stockCount} stock · '
                                  '${dealers[i].soldCount} sold',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
