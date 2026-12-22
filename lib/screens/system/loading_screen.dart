import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

/// Cold-start skeleton — "what every list/dashboard shows on first paint."
class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.pageBackground,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppColors.header,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _bar(90, 11, Colors.white.withValues(alpha: 0.22)),
                const SizedBox(height: 9),
                _bar(150, 18, Colors.white.withValues(alpha: 0.3)),
                const SizedBox(height: 18),
                Container(
                  height: 118,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadii.md),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 88,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    height: 88,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: _bar(120, 14, const Color(0xFFE4E4E4)),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                // Rows a short screen has no room for are cut off, not
                // overflowed.
                child: SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: Column(
                    children: [
                      for (var i = 0; i < 4; i++) ...[
                        Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEDEBF0),
                                borderRadius: BorderRadius.circular(
                                  AppRadii.sm,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _bar(
                                    double.infinity,
                                    11,
                                    const Color(0xFFEDEBF0),
                                    widthFactor: 0.6,
                                  ),
                                  const SizedBox(height: 7),
                                  _bar(
                                    double.infinity,
                                    9,
                                    const Color(0xFFF2F0F4),
                                    widthFactor: 0.4,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (i != 3) const SizedBox(height: 16),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(double width, double height, Color color, {double? widthFactor}) {
    final bar = Container(
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
    );
    if (widthFactor != null) {
      return FractionallySizedBox(widthFactor: widthFactor, child: bar);
    }
    return SizedBox(width: width, child: bar);
  }
}
