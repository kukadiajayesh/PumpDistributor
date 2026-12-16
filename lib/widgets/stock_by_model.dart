import 'package:flutter/material.dart';
import '../models/stock.dart';
import '../theme/app_theme.dart';

/// Product-wise stock: one chip per product type with the units held, so a
/// sender can see what they can actually send of each type.
class StockByModelChips extends StatelessWidget {
  const StockByModelChips({super.key, required this.items});
  final List<StockByModel> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final m in items)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.gold.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${m.label}  '),
                  TextSpan(
                    text: '${m.count}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
      ],
    );
  }
}
