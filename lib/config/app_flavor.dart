import 'package:flutter/widgets.dart';

/// Which installable app this build is. One codebase, three separately
/// distributed apps (own package/bundle id per flavor) — see
/// `android/app/build.gradle.kts` product flavors and the iOS
/// `Debug|Release|Profile-<flavor>` build configurations.
enum AppFlavor { admin, distributor, dealer }

/// Per-flavor branding: display name and header-bar color. Everything else
/// in the UI — buttons, icons, the login/success screens — stays the shared
/// brand green regardless of flavor.
@immutable
class AppFlavorConfig {
  const AppFlavorConfig({
    required this.flavor,
    required this.appTitle,
    required this.headerColor,
  });

  final AppFlavor flavor;
  final String appTitle;
  final Color headerColor;

  /// Set once at boot by whichever `main_*.dart` entrypoint ran.
  static late AppFlavorConfig current;

  static const admin = AppFlavorConfig(
    flavor: AppFlavor.admin,
    appTitle: 'Vedarya Admin',
    headerColor: Color(0xFF163726),
  );

  static const distributor = AppFlavorConfig(
    flavor: AppFlavor.distributor,
    appTitle: 'Vedarya Distributor',
    headerColor: Color(0xFF1E3A5F),
  );

  static const dealer = AppFlavorConfig(
    flavor: AppFlavor.dealer,
    appTitle: 'Vedarya Dealer',
    headerColor: Color(0xFF5C1F3A),
  );
}
