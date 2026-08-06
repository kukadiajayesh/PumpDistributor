import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class AdminReturnDetailScreen extends StatelessWidget {
  const AdminReturnDetailScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final item = state.selectedReturn;
    if (item == null) {
      return const EmptyState(
        title: 'No escalation selected',
        body: 'Pick one from the returns queue to review it.',
      );
    }
    return Column(
      children: [
        Container(
          width: double.infinity,
          color: AppColors.navy,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleIconButton(
                    icon: const AppIcon(AppIcons.arrowLeft, size: 20),
                    onTap: () => state.go('aReturns'),
                    background: Colors.white.withValues(alpha: 0.08),
                    foreground: Colors.white,
                    border: Colors.white.withValues(alpha: 0.25),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    item.id,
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
                item.serial,
                style: monoStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${item.modelLabel ?? "—"}\n${item.saleSummary}',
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
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const EyebrowLabel('Reported fault'),
                        const SizedBox(height: 7),
                        Text(
                          item.reason,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textPrimary,
                            height: 1.5,
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 14),
                          child: Divider(height: 1),
                        ),
                        _kv('Escalated by', item.dealerLine),
                        const SizedBox(height: 9),
                        _kv('Under distributor', item.distributorLine),
                        const SizedBox(height: 9),
                        _kv('Farmer', item.farmerLine),
                        if (item.replacementSerial != null) ...[
                          const SizedBox(height: 9),
                          _kv('Replaced with', item.replacementSerial!, mono: true),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const EyebrowLabel('Original invoice'),
                        const SizedBox(height: 10),
                        Container(
                          height: 120,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF2F0F4),
                            borderRadius: BorderRadius.circular(AppRadii.sm),
                          ),
                          child: Text(
                            item.invoicePath ?? 'no invoice on file',
                            style: monoStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                              color: const Color(0xFF8B8B8B),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (item.isAccepted) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.green.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadii.md),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            decoration: const BoxDecoration(
                              color: AppColors.green,
                              shape: BoxShape.circle,
                            ),
                            child: const AppIcon(
                              AppIcons.check,
                              size: 13,
                              strokeWidth: 2.4,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Accepted. Credit note issued to '
                              '${item.distributorName ?? item.dealerName ?? "the dealer"}.',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.greenDark,
                                fontWeight: FontWeight.w600,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  // Once Admin has decided, the actions are replaced by the
                  // outcome rather than offering a second decision.
                  if (item.isPending)
                    Row(
                      children: [
                        Expanded(
                          child: OutlinePillButton(
                            label: 'Reject',
                            foreground: AppColors.red,
                            height: 50,
                            onPressed: () {
                              if (!state.resolvingReturn) state.rejectReturn();
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: PrimaryPillButton(
                            label: state.resolvingReturn
                                ? 'Saving…'
                                : 'Accept return',
                            height: 50,
                            loading: state.resolvingReturn,
                            onPressed: state.resolvingReturn
                                ? null
                                : state.acceptReturn,
                          ),
                        ),
                      ],
                    )
                  else
                    Text(
                      'This escalation was ${item.status.wire}'
                      '${item.resolvedAt == null ? '' : ' · ${item.ageLabel}'}.',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  if (state.toast.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    ToastBanner(message: state.toast),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _kv(String k, String v, {bool mono = false}) {
    return KeyValueRow(
      label: k,
      value: v,
      mono: mono,
      valueWeight: FontWeight.w600,
    );
  }
}
