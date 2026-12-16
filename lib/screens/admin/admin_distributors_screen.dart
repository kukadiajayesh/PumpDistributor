import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/dashboard_bits.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../widgets/common.dart';
import '../../models/organization.dart';

class AdminDistributorsScreen extends StatefulWidget with PinnedHeaderScreen {
  const AdminDistributorsScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AdminDistributorsScreen> createState() =>
      _AdminDistributorsScreenState();
}

class _AdminDistributorsScreenState extends State<AdminDistributorsScreen> {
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
      header: BrandHeader(
        eyebrow: 'Admin',
        title: 'Distributors',
        trailing: HeaderPillButton(
          label: '+ Add',
          onTap: () => s.go('aDistNew'),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: SearchField(
              controller: _q,
              placeholder: 'Search by name, place or GST',
              onChanged: s.setQ,
            ),
          ),
          Expanded(
            child: Builder(
              builder: (context) {
                final list = s.distributorsFiltered;
                if (list.isEmpty) {
                  return EmptyState(
                    icon: s.q.isEmpty ? AppIcons.users : AppIcons.search,
                    title: s.q.isEmpty ? 'No distributors yet' : 'No matches',
                    body: s.q.isEmpty
                        ? 'Add your first distributor to start moving stock.'
                        : 'Nothing matches “${s.q}”. Try a different name or place.',
                  );
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                  children: [
                    // Rows rise into place one after the next. Keyed on the row
                    // itself, so filtering animates only what actually arrives:
                    // rows that survive a keystroke stay put instead of the
                    // whole list flashing on every letter typed.
                    for (final (i, d) in list.indexed) ...[
                      EntranceIn(
                        key: ValueKey(d.id),
                        index: i,
                        child: _DistributorRow(
                          distributor: d,
                          onTap: () => s.openOrg(d),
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

class _DistributorRow extends StatelessWidget {
  const _DistributorRow({required this.distributor, required this.onTap});
  final OrgSummary distributor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TapScale(
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppRadii.md),
          boxShadow: AppShadows.card,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadii.md),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  InitialsBadge(
                    text: distributor.initials,
                    imagePath: distributor.avatarPath,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          distributor.name,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          distributor.place,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${distributor.dealerCount} dealers · '
                          '${distributor.stockCount} in stock',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.gold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const AppIcon(
                    AppIcons.chevronRight,
                    size: 18,
                    color: AppColors.iconMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
