import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'state/app_state.dart';
import 'theme/app_icons.dart';
import 'theme/app_motion.dart';
import 'theme/app_theme.dart';
import 'widgets/bottom_nav.dart';
import 'widgets/common.dart';

import 'screens/auth/login_screen.dart';
import 'screens/auth/forgot_screen.dart';
import 'screens/auth/sent_screen.dart';
import 'screens/auth/set_password_screen.dart';

import 'screens/admin/admin_dashboard_screen.dart';
import 'screens/admin/admin_distributors_screen.dart';
import 'screens/admin/admin_distributor_new_screen.dart';
import 'screens/admin/admin_distributor_detail_screen.dart';
import 'screens/admin/admin_transfers_screen.dart';
import 'screens/admin/admin_transfer_new_screen.dart';
import 'screens/admin/admin_transfer_done_screen.dart';
import 'screens/admin/admin_transfer_detail_screen.dart';
import 'screens/admin/admin_returns_screen.dart';
import 'screens/admin/admin_return_detail_screen.dart';
import 'screens/admin/admin_sales_screen.dart';
import 'screens/admin/admin_lookup_screen.dart';
import 'screens/admin/admin_product_types_screen.dart';

import 'screens/distributor/distributor_dashboard_screen.dart';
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
import 'screens/dealer/return_done_screen.dart';
import 'screens/dealer/dealer_return_new_screen.dart';
import 'screens/dealer/dealer_stock_screen.dart';
import 'screens/dealer/dealer_lookup_screen.dart';

import 'screens/incoming_transfers_screen.dart';
import 'screens/incoming_transfer_detail_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/org_created_screen.dart';
import 'screens/system/profile_screen.dart';
import 'screens/system/loading_screen.dart';
import 'screens/system/offline_screen.dart';
import 'widgets/account_sheet.dart';
import 'widgets/org_manage_sheet.dart';
import 'widgets/org_picker_sheet.dart';
import 'widgets/sales_filter_sheet.dart';
import 'widgets/transfer_filter_sheet.dart';
import 'widgets/upgrade_sheet.dart';

/// Screens that show the Admin bottom tab bar, and the tab list itself —
/// ported 1:1 from the prototype's `tabsAdmin`/`tabC` sets.
const _adminTabScreens = ['aDash', 'aTransfers', 'aDist', 'aReturns', 'aSales'];
const _distTabScreens = ['dDash', 'dStock', 'dDealers', 'dSales'];
const _dealerTabScreens = ['lDash', 'lSales', 'lStock', 'lLookup'];

// Only the tabs that actually own a queue carry an alert dot. Admin has no
// "ship" action, so TRANSFERS is a log rather than a to-do list, and every
// escalation is resolved the moment it's raised, so RETURNS is a log too —
// showing a dot for work nobody has to do is how a badge stops meaning
// anything.

List<NavTabItem> _adminTabs(AppState state) => [
  const NavTabItem(icon: AppIcons.house, label: 'HOME', screen: 'aDash'),
  const NavTabItem(
    icon: AppIcons.send,
    label: 'TRANSFERS',
    screen: 'aTransfers',
  ),
  const NavTabItem(
    icon: AppIcons.package,
    label: 'DISTRIBUTOR',
    screen: 'aDist',
  ),
  const NavTabItem(
    icon: AppIcons.rotateCcw,
    label: 'RETURNS',
    screen: 'aReturns',
  ),
  const NavTabItem(
    icon: AppIcons.indianRupee,
    label: 'SALES',
    screen: 'aSales',
  ),
];

List<NavTabItem> _distTabs(AppState state) => [
  const NavTabItem(icon: AppIcons.house, label: 'HOME', screen: 'dDash'),
  const NavTabItem(icon: AppIcons.package, label: 'STOCK', screen: 'dStock'),
  const NavTabItem(icon: AppIcons.users, label: 'DEALERS', screen: 'dDealers'),
  const NavTabItem(
    icon: AppIcons.indianRupee,
    label: 'SALES',
    screen: 'dSales',
  ),
];

List<NavTabItem> _dealerTabs(AppState state) => [
  NavTabItem(icon: AppIcons.house, label: 'HOME', screen: 'lDash'),
  const NavTabItem(
    icon: AppIcons.indianRupee,
    label: 'SALES',
    screen: 'lSales',
  ),
  const NavTabItem(icon: AppIcons.package, label: 'STOCK', screen: 'lStock'),
  const NavTabItem(icon: AppIcons.search, label: 'CHECK', screen: 'lLookup'),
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
    // `sysProfile` now has its own back button (see ProfileScreen), so it
    // drops the tab bar rather than keeping whichever role's the user
    // arrived with — a screen you leave by pressing back doesn't also need a
    // second way out.
    final tabRole = _adminTabScreens.contains(screen)
        ? 'admin'
        : _distTabScreens.contains(screen)
        ? 'dist'
        : _dealerTabScreens.contains(screen)
        ? 'dealer'
        : null;

    final bottomNav = switch (tabRole) {
      'admin' => RoleBottomNav(
        key: const ValueKey('nav-admin'),
        items: _adminTabs(state),
        current: screen,
        onSelect: (s) => state.go(s, asRoot: true),
      ),
      'dist' => RoleBottomNav(
        key: const ValueKey('nav-dist'),
        items: _distTabs(state),
        current: screen,
        onSelect: (s) => state.go(s, asRoot: true),
        center: NavCenterAction(
          icon: AppIcons.send,
          label: 'Send to dealer',
          onTap: state.startNewTransfer,
        ),
      ),
      'dealer' => RoleBottomNav(
        key: const ValueKey('nav-dealer'),
        items: _dealerTabs(state),
        current: screen,
        onSelect: (s) => state.go(s, asRoot: true),
        center: NavCenterAction(
          icon: AppIcons.plus,
          label: 'Record a sale',
          onTap: () => state.go('lSell1'),
        ),
      ),
      _ => null,
    };

    // The keyboard pushes the bar up over what is being typed for, so the bar
    // steps aside while it is open.
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final shownNav = keyboardOpen ? null : bottomNav;

    // Sign-in is the only screen whose background runs to the device edges.
    // `SafeArea` still keeps the form clear of the status bar and the gesture
    // bar, but the insets it carves out are painted by the Scaffold — so
    // leaving that light banded the forest artwork top and bottom on a device
    // with system bars. Every other screen keeps the light page background,
    // including the white `forgot` and `sent` screens.
    final isSignIn = screen == 'login';

    final scaffold = Scaffold(
      backgroundColor: isSignIn ? AppColors.forest : AppColors.pageBackground,
      // The nav bar lives inside this same Stack, as a Positioned sibling of
      // the screen content, rather than in Scaffold's own `bottomNavigationBar`
      // slot. That slot sits *outside* the body, so a sheet's Positioned.fill
      // — sized to the body alone — used to leave the tab bar showing (and
      // tappable) beneath every open sheet. One Stack for both means the
      // sheets' scrim and slide-up panel cover the tab bar too.
      //
      // The Stack runs to the device edges, so a scrim dims all of it; the
      // screens, the tab bar and the toast each keep clear of the system bars
      // themselves.
      body: Stack(
        children: [
          // Screens are swapped by id rather than pushed, so the transition
          // between them is explicit. Its direction comes from the state:
          // pushes come in from the trailing edge, a back press reverses it,
          // and tab hops cut over instantly — tabs are siblings, not a stack.
          Positioned.fill(
            child: SafeArea(
              // The tab bar runs on down behind the gesture bar and pads
              // itself clear of it.
              bottom: shownNav == null,
              child: Column(
                children: [
                  Expanded(
                    // The bar takes the bottom inset, so the screen must not
                    // pad for it again. Read below the Scaffold, which has
                    // already taken the keyboard off.
                    child: Builder(
                      builder: (context) => MediaQuery.removePadding(
                        context: context,
                        removeBottom: true,
                        child: switch (tabRole) {
                          // The floating button's notch shows the screen behind
                          // it, so those screens run down under the bar.
                          'dist' || 'dealer' => ExtendBelow(
                            extra: shownNav == null ? 0 : kNavNotchDepth,
                            child: ScreenTransition(
                              screenId: screen,
                              direction: NavDirection.fromSign(
                                state.navDirection,
                              ),
                              child: _buildScreen(screen),
                            ),
                          ),
                          _ => ScreenTransition(
                            screenId: screen,
                            direction: NavDirection.fromSign(
                              state.navDirection,
                            ),
                            child: _buildScreen(screen),
                          ),
                        },
                      ),
                    ),
                  ),
                  // The bar comes and goes as the user moves between tabbed
                  // screens and the screens opened from them. It is shown or
                  // hidden at once: fading or collapsing it reads as the
                  // toolbar blinking on every navigation.
                  ?shownNav,
                ],
              ),
            ),
          ),
          // Sheets sit over the screen they were opened from — and, now
          // that the nav bar is inside this Stack rather than Scaffold's
          // separate slot, over the tab bar too — above both but below the
          // toast so a confirmation is never hidden by the sheet that
          // produced it. Keyed by org id so switching rows rebuilds the
          // fields rather than reusing the previous row's controllers.
          //
          // The host stays mounted with a null child once the sheet closes:
          // `manageOrg` is already gone by then, so without something holding
          // the last panel there would be nothing left to animate out.
          Positioned.fill(
            child: BottomSheetPresence(
              onDismiss: state.closeManage,
              dismissible: !state.busyManagingOrg,
              child: state.manageOrg == null
                  ? null
                  : OrgManageSheet(
                      key: ValueKey(state.manageOrg!.id),
                      state: state,
                    ),
            ),
          ),
          // The account editors reached from the profile screen. Its own
          // host rather than a branch of the one above: the two are opened
          // from different screens and never coexist, and sharing a slot
          // would cross-fade one into the other on the way out.
          Positioned.fill(
            child: BottomSheetPresence(
              onDismiss: state.closeAccountSheet,
              dismissible: !state.busyOnAccountSheet,
              child: state.accountSheet == null
                  ? null
                  : AccountSheetPanel(
                      key: ValueKey(state.accountSheet),
                      state: state,
                      sheet: state.accountSheet!,
                    ),
            ),
          ),
          // The transfer-list filter sheet, opened from the admin "Stock
          // transfers" header. Its own host since it's unrelated to the
          // sheets above and can be dismissed independently.
          Positioned.fill(
            child: BottomSheetPresence(
              onDismiss: state.closeTransferFilter,
              child: state.transferFilterOpen
                  ? TransferFilterSheet(state: state)
                  : null,
            ),
          ),
          // The sales-list filter sheet, shared by the admin, distributor
          // and dealer "Sales" screens.
          Positioned.fill(
            child: BottomSheetPresence(
              onDismiss: state.closeSalesFilter,
              child: state.salesFilterOpen
                  ? SalesFilterSheet(state: state)
                  : null,
            ),
          ),
          // The "send to distributor/dealer" picker opened from the
          // transfer screens, and the single-pick distributor/dealer
          // fields on the sales filter sheet above — see
          // `AppState.orgPickerPurpose`. Hosted last (on top) so that when
          // it's opened from the sales filter sheet, it renders above that
          // sheet's own scrim rather than underneath it.
          Positioned.fill(
            child: BottomSheetPresence(
              onDismiss: state.closeOrgPicker,
              child: state.orgPicker == null
                  ? null
                  : OrgPickerSheet(
                      key: ValueKey(state.orgPicker),
                      state: state,
                    ),
            ),
          ),
          // Flash messages float above whatever screen is showing. They used
          // to be rendered inline by four screens only, so half the app's
          // confirmations and error messages were raised and never seen.
          Positioned(
            left: 20,
            right: 20,
            // Above the tab bar where there is one, so it stays usable.
            bottom:
                MediaQuery.paddingOf(context).bottom +
                (shownNav == null
                    ? 20
                    : 12 +
                          RoleBottomNav.reach(
                            context,
                            hasCenter: shownNav.center != null,
                          )),
            child: IgnorePointer(
              child: AnimatedPresence(
                duration: AppDurations.base,
                transitionBuilder: (context, eased, child) => FadeTransition(
                  opacity: eased,
                  child: SlideTransition(
                    position: eased.drive(
                      Tween(begin: const Offset(0, 0.6), end: Offset.zero),
                    ),
                    child: child,
                  ),
                ),
                child: state.toast.isEmpty
                    ? null
                    : ToastBanner(message: state.toast),
              ),
            ),
          ),
          // Upgrade sheet. Takes precedence over everything (top of stack).
          Positioned.fill(
            child: BottomSheetPresence(
              onDismiss: state.closeUpgradeSheet,
              dismissible: !(state.upgradeConfig?.forceUpdate ?? false),
              child: state.showUpgradeSheet ? UpgradeSheet(state: state) : null,
            ),
          ),
        ],
      ),
    );

    // The overlay style has to be declared on *every* screen, not just the
    // dark one. It is a single global setting, so a screen that declares
    // nothing simply keeps whatever the last one asked for — which left the
    // whole app wearing sign-in's white icons, invisible on the light
    // backgrounds behind them from the first screen after login onwards.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isSignIn
          // Dark forest behind the system bars needs light icons, or the clock
          // and the gesture pill disappear into it.
          ? SystemUiOverlayStyle.light.copyWith(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.light,
              statusBarBrightness: Brightness.dark,
              systemNavigationBarColor: AppColors.forest,
              systemNavigationBarIconBrightness: Brightness.light,
            )
          // Everywhere else the bars sit on the light page background, so the
          // icons have to be dark. The gesture bar takes the colour of what
          // actually paints behind it: the white tab bar where there is one,
          // the scaffold otherwise.
          : SystemUiOverlayStyle.dark.copyWith(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.dark,
              statusBarBrightness: Brightness.light,
              systemNavigationBarColor: bottomNav != null
                  ? Colors.white
                  : AppColors.pageBackground,
              systemNavigationBarIconBrightness: Brightness.dark,
            ),
      // Tapping empty space puts the keyboard away. iOS number pads have no
      // Done key, and the tab bar stays hidden until the keyboard goes.
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        excludeFromSemantics: true,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: scaffold,
      ),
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
      case 'setPw':
        return SetPasswordScreen(state: state);

      case 'aDash':
        return AdminDashboardScreen(state: state);
      case 'aDist':
        return AdminDistributorsScreen(state: state);
      case 'aDistNew':
        return AdminDistributorNewScreen(state: state);
      // Shared with 'dDealerDone' — the screen reads which noun to use from
      // the state, and the id prefix picks the surrounding shell.
      case 'aDistDone':
        return OrgCreatedScreen(state: state);
      case 'aDistDetail':
        return AdminDistributorDetailScreen(state: state);
      case 'aTransfers':
        return AdminTransfersScreen(state: state);
      case 'aTransferNew':
        return AdminTransferNewScreen(state: state);
      case 'aTransferDone':
        return AdminTransferDoneScreen(state: state);
      case 'aTransferDetail':
        return AdminTransferDetailScreen(state: state);
      case 'aReturns':
        return AdminReturnsScreen(state: state);
      case 'aReturnDetail':
        return AdminReturnDetailScreen(state: state);
      case 'aSales':
        return AdminSalesScreen(state: state);
      case 'aNotif':
        return NotificationsScreen(state: state);
      case 'aLookup':
        return AdminLookupScreen(state: state);
      case 'aTypes':
        return AdminProductTypesScreen(state: state);

      case 'dDash':
        return DistributorDashboardScreen(state: state);
      case 'dDealers':
        return DistributorDealersScreen(state: state);
      case 'dDealerNew':
        return DistributorDealerNewScreen(state: state);
      case 'dDealerDone':
        return OrgCreatedScreen(state: state);
      case 'dTransferNew':
        return DistributorTransferNewScreen(state: state);
      case 'dStock':
        return DistributorStockScreen(state: state);
      case 'dTransferDetail':
        return AdminTransferDetailScreen(state: state);
      case 'dSales':
        return DistributorSalesScreen(state: state);
      case 'dIncoming':
        return IncomingTransfersScreen(state: state);
      case 'dIncomingDetail':
        return IncomingTransferDetailScreen(state: state);
      case 'dReturnNew':
        return DealerReturnNewScreen(state: state);
      case 'dLookup':
        return DealerLookupScreen(state: state);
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
      case 'dReturnDone' || 'lReturnDone':
        return ReturnDoneScreen(state: state);
      case 'lRepDone':
        return DealerRepDoneScreen(state: state);
      case 'lReturnNew':
        return DealerReturnNewScreen(state: state);
      case 'lStock':
        return DealerStockScreen(state: state);
      case 'lLookup':
        return DealerLookupScreen(state: state);
      case 'lIncoming':
        return IncomingTransfersScreen(state: state);
      case 'lIncomingDetail':
        return IncomingTransferDetailScreen(state: state);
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
