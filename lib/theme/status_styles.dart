import 'package:flutter/material.dart';
import 'app_theme.dart';

/// Pill colours for warranty chips.
///
/// This is all that remains of the old `lib/data/mock_data.dart`: presentation
/// only. Every table that used to live there — transfers, dealers, sales,
/// returns, notifications — now comes from the database via `PumpRepository`.
class StatusStyle {
  const StatusStyle(this.tint, this.color);
  final Color tint;
  final Color color;
}

/// Pill colour for a warranty term. The term itself comes from the database.
StatusStyle warrantyTint(int months) => switch (months) {
  12 => const StatusStyle(Color(0x2E2E9F5B), Color(0xFF1F6B3E)),
  6 => const StatusStyle(Color(0x248F6415), AppColors.gold),
  _ => const StatusStyle(Color(0x29DC693C), Color(0xFFB4522C)),
};
