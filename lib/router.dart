import 'package:flutter/material.dart';
import 'state/app_state.dart';
import 'theme/app_icons.dart';
import 'theme/app_theme.dart';
import 'widgets/bottom_nav.dart';
import 'widgets/common.dart';

import 'screens/auth/login_screen.dart';
import 'screens/auth/forgot_screen.dart';
import 'screens/auth/sent_screen.dart';

import 'screens/admin/admin_dashboard_screen.dart';
import 'screens/admin/admin_distributors_screen.dart';
import 'screens/admin/admin_distributor_new_screen.dart';
import 'screens/admin/admin_distributor_detail_screen.dart';
import 'screens/admin/admin_transfers_screen.dart';
import 'screens/admin/admin_transfer_new_screen.dart';
import 'screens/admin/admin_transfer_detail_screen.dart';
import 'screens/admin/admin_returns_screen.dart';
import 'screens/admin/admin_return_detail_screen.dart';
import 'screens/admin/admin_sales_screen.dart';
import 'screens/admin/admin_reports_screen.dart';
import 'screens/admin/admin_lookup_screen.dart';

import 'screens/distributor/distributor_dashboard_screen.dart';
import 'screens/distributor/distributor_incoming_screen.dart';
import 'screens/distributor/distributor_dealers_screen.dart';
import 'screens/distributor/distributor_dealer_new_screen.dart';
import 'screens/distributor/distributor_transfer_new_screen.dart';
import 'screens/distributor/distributor_stock_screen.dart';
import 'screens/distributor/distributor_sales_screen.dart';

import 'screens/dealer/dealer_dashboard_screen.dart';
import 'screens/dealer/dealer_sell1_screen.dart';
import 'screens/dealer/dealer_sell2_screen.dart';
import 'screens/dealer/dealer_sell3_screen.dart';
import 'screens/dealer/dealer_sell_done_screen.dart';
import 'screens/dealer/dealer_sales_screen.dart';
import 'screens/dealer/dealer_sale_detail_screen.dart';
import 'screens/dealer/dealer_rep1_screen.dart';
import 'screens/dealer/dealer_rep2_screen.dart';
import 'screens/dealer/dealer_rep_done_screen.dart';
import 'screens/dealer/dealer_return_new_screen.dart';
import 'screens/dealer/dealer_stock_screen.dart';
import 'screens/dealer/dealer_lookup_screen.dart';

import 'screens/notifications_screen.dart';
import 'screens/system/profile_screen.dart';
import 'screens/system/loading_screen.dart';
import 'screens/system/offline_screen.dart';

/// Screens that show the Admin bottom tab bar, and the tab list itself —
/// ported 1:1 from the prototype's `tabsAdmin`/`tabC` sets.
const _adminTabScreens = ['aDash', 'aTransfers', 'aDist', 'aReturns', 'aSales'];
const _distTabScreens = ['dDash', 'dIncoming', 'dStock', 'dDealers', 'dSales'];
const _dealerTabScreens = ['lDash', 'lSales', 'lStock', 'lLookup'];

List<NavTabItem> _adminTabs() => const [
  NavTabItem(icon: AppIcons.house, label: 'HOME', screen: 'aDash'),
  NavTabItem(icon: AppIcons.send, label: 'TRANSFERS', screen: 'aTransfers'),
  NavTabItem(icon: AppIcons.package, label: 'NETWORK', screen: 'aDist'),
  NavTabItem(icon: AppIcons.rotateCcw, label: 'RETURNS', screen: 'aReturns'),
  NavTabItem(icon: AppIcons.indianRupee, label: 'SALES', screen: 'aSales'),
];

List<NavTabItem> _distTabs() => const [
  NavTabItem(icon: AppIcons.house, label: 'HOME', screen: 'dDash'),
  NavTabItem(icon: AppIcons.inbox, label: 'INCOMING', screen: 'dIncoming'),
  NavTabItem(icon: AppIcons.package, label: 'STOCK', screen: 'dStock'),
  NavTabItem(icon: AppIcons.users, label: 'DEALERS', screen: 'dDealers'),
  NavTabItem(icon: AppIcons.indianRupee, label: 'SALES', screen: 'dSales'),
];

List<NavTabItem> _dealerTabs() => const [
  NavTabItem(icon: AppIcons.house, label: 'HOME', screen: 'lDash'),
  NavTabItem(icon: AppIcons.indianRupee, label: 'SALES', screen: 'lSales'),
  NavTabItem(icon: AppIcons.package, label: 'STOCK', screen: 'lStock'),
  NavTabItem(icon: AppIcons.search, label: 'CHECK', screen: 'lLookup'),
];

/// Builds the widget for the current `state.screen`, plus the bottom nav
/// (if any) for the current screen — this is the whole "router": a flat
/// id → widget switch, mirroring the prototype's own `is.<screen>` switch
/// rather than introducing named/pushed routes.
class AppRouter extends StatelessWidget {
  const AppRouter({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final screen = state.screen;
    // `sysProfile` is role-neutral: it keeps whichever role's tab bar the user
    // arrived with, matching the prototype's `tabsAdmin/tabsDist/tabsDealer`
    // which each also fire on `sysProfile && role === <theirs>`.
    final tabRole = screen == 'sysProfile'
        ? state.role
        : _adminTabScreens.contains(screen)
        ? 'admin'
        : _distTabScreens.contains(screen)
        ? 'dist'
        : _dealerTabScreens.contains(screen)
        ? 'dealer'
        : null;

    final bottomNav = switch (tabRole) {
      'admin' => RoleBottomNav(
        items: _adminTabs(),
        current: screen,
        onSelect: (s) => state.go(s, asRoot: true),
      ),
      'dist' => RoleBottomNav(
        items: _distTabs(),
        current: screen,
        onSelect: (s) => state.go(s, asRoot: true),
      ),
      'dealer' => RoleBottomNav(
        items: _dealerTabs(),
        current: screen,
        onSelect: (s) => state.go(s, asRoot: true),
      ),
      _ => null,
    };

    return Scaffold(
      backgroundColor: AppColors.pageBackground,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(child: _buildScreen(screen)),
            // Flash messages float above whatever screen is showing. They used
            // to be rendered inline by four screens only, so half the app's
            // confirmations and error messages were raised and never seen.
            if (state.toast.isNotEmpty)
              Positioned(
                left: 20,
                right: 20,
                bottom: 20,
                child: IgnorePointer(child: ToastBanner(message: state.toast)),
              ),
          ],
        ),
      ),
      bottomNavigationBar: bottomNav,
    );
  }

  Widget _buildScreen(String screen) {
    switch (screen) {
      case 'login':
        return LoginScreen(state: state);
      case 'forgot':
        return ForgotScreen(state: state);
      case 'sent':
        return SentScreen(state: state);

      case 'aDash':
        return AdminDashboardScreen(state: state);
      case 'aDist':
        return AdminDistributorsScreen(state: state);
      case 'aDistNew':
        return AdminDistributorNewScreen(state: state);
      case 'aDistDetail':
        return AdminDistributorDetailScreen(state: state);
      case 'aTransfers':
        return AdminTransfersScreen(state: state);
      case 'aTransferNew':
        return AdminTransferNewScreen(state: state);
      case 'aTransferDetail':
        return AdminTransferDetailScreen(state: state);
      case 'aReturns':
        return AdminReturnsScreen(state: state);
      case 'aReturnDetail':
        return AdminReturnDetailScreen(state: state);
      case 'aSales':
        return AdminSalesScreen(state: state);
      case 'aReports':
        return AdminReportsScreen(state: state);
      case 'aNotif':
        return NotificationsScreen(state: state);
      case 'aLookup':
        return AdminLookupScreen(state: state);

      case 'dDash':
        return DistributorDashboardScreen(state: state);
      case 'dIncoming':
        return DistributorIncomingScreen(state: state);
      case 'dDealers':
        return DistributorDealersScreen(state: state);
      case 'dDealerNew':
        return DistributorDealerNewScreen(state: state);
      case 'dTransferNew':
        return DistributorTransferNewScreen(state: state);
      case 'dStock':
        return DistributorStockScreen(state: state);
      case 'dSales':
        return DistributorSalesScreen(state: state);
      case 'dNotif':
        return NotificationsScreen(state: state);

      case 'lDash':
        return DealerDashboardScreen(state: state);
      case 'lSell1':
        return DealerSell1Screen(state: state);
      case 'lSell2':
        return DealerSell2Screen(state: state);
      case 'lSell3':
        return DealerSell3Screen(state: state);
      case 'lSellDone':
        return DealerSellDoneScreen(state: state);
      case 'lSales':
        return DealerSalesScreen(state: state);
      case 'lSaleDetail':
        return DealerSaleDetailScreen(state: state);
      case 'lRep1':
        return DealerRep1Screen(state: state);
      case 'lRep2':
        return DealerRep2Screen(state: state);
      case 'lRepDone':
        return DealerRepDoneScreen(state: state);
      case 'lReturnNew':
        return DealerReturnNewScreen(state: state);
      case 'lStock':
        return DealerStockScreen(state: state);
      case 'lLookup':
        return DealerLookupScreen(state: state);
      case 'lNotif':
        return NotificationsScreen(state: state);

      case 'sysProfile':
        return ProfileScreen(state: state);
      case 'sysLoading':
        return const LoadingScreen();
      case 'sysOffline':
        return OfflineScreen(onRetry: state.back);

      default:
        return LoginScreen(state: state);
    }
  }
}
