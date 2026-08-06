import 'package:flutter/material.dart';
import 'app_theme.dart';

/// Pill colours for the status and warranty chips.
///
/// This is all that remains of the old `lib/data/mock_data.dart`: presentation
/// only. Every table that used to live there — transfers, dealers, sales,
/// returns, notifications — now comes from the database via `PumpRepository`.
class StatusStyle {
  const StatusStyle(this.tint, this.color);
  final Color tint;
  final Color color;
}

/// Keyed by the wire values of the `transfer_status` / `return_status` enums,
/// which is what the status pills render as their label.
const Map<String, StatusStyle> kStatusStyle = {
  'created': StatusStyle(Color(0x29DC693C), Color(0xFFB4522C)),
  // rgba(143,100,21,.14) — the prototype's `shipped` tint, now brand gold.
  'shipped': StatusStyle(Color(0x248F6415), AppColors.gold),
  'delivered': StatusStyle(Color(0x2E2E9F5B), Color(0xFF1F6B3E)),
  'pending': StatusStyle(Color(0x24ED3835), Color(0xFFC22E2B)),
  'accepted': StatusStyle(Color(0x2E2E9F5B), Color(0xFF1F6B3E)),
  'rejected': StatusStyle(Color(0x24ED3835), Color(0xFFC22E2B)),
};

/// Pill colour for a warranty term. The term itself comes from the database.
StatusStyle warrantyTint(int months) => switch (months) {
  12 => const StatusStyle(Color(0x2E2E9F5B), Color(0xFF1F6B3E)),
  6 => const StatusStyle(Color(0x248F6415), AppColors.gold),
  _ => const StatusStyle(Color(0x29DC693C), Color(0xFFB4522C)),
};
