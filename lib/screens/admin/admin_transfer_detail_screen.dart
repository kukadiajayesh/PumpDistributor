import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/timeline.dart';

class AdminTransferDetailScreen extends StatelessWidget {
  const AdminTransferDetailScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final serials = List.generate(
      12,
      (i) => (6260001 + i).toString().padLeft(8, '0'),
    );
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
                    onTap: () => state.go('aTransfers'),
                    background: Colors.white.withValues(alpha: 0.08),
                    foreground: Colors.white,
                    border: Colors.white.withValues(alpha: 0.25),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    'TRF-2261',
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
              const Text(
                '100 units',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '06260001 – 06260100',
                style: monoStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'To Krishna Agri Distributors · Nashik',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Status',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  AppCard(
                    child: TimelineList(
                      steps: const [
                        TimelineStepData(
                          title: 'Created by Admin',
                          when: 'Jul 24, 2026 · 10:12',
                          done: false,
                        ),
                        TimelineStepData(
                          title: 'Marked shipped',
                          when: 'Jul 24, 2026 · 16:40',
                          done: false,
                        ),
                        TimelineStepData(
                          title: 'Delivery confirmed by distributor',
                          when: 'Jul 26, 2026 · 09:05',
                          done: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Serials in transfer',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final s in serials)
                              SerialChip(
                                text: s,
                                borderColor: Colors.transparent,
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          '+ 88 more serials',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.cerulean,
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
