import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:common_widgets/common_widgets.dart';
import '../../../core/models/user.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/user_prefs_store.dart';
import '../../../services/realtime_socket_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/widgets/sign_out_action.dart';
import '../../config/providers/business_config_provider.dart';

// Import owner screens
import 'owner_billing_screen.dart';
import 'owner_billing_history_screen.dart';
import 'owner_sales_returns_screen.dart';
import 'owner_due_payments_screen.dart';

typedef _OwnerDestination = ({
  IconData icon,
  IconData selectedIcon,
  String label,
  String description,
  String path,
});

/// Persistent navigation for the seller console.
///
/// Tabs rather than one scrolling page: a seller switching between stock and
/// the order queue should never lose their place in either. The customer
/// storefront is available directly beside the dashboard; CMS pages remain
/// separate management destinations. CMS pages (SPEC-18) live in the
/// sidebar's STOREFRONT group and the bottom bar's "More" sheet on phones.
class OwnerShell extends StatefulWidget {
  const OwnerShell({
    super.key,
    required this.child,
    required this.currentLocation,
  });

  final Widget child;
  final String currentLocation;

  /// Main seller destinations. Phones place "More" after these items.
  static const List<_OwnerDestination> destinations = [
    (
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard,
      label: 'Dashboard',
      description: 'Store performance and activity',
      path: '/owner',
    ),
    (
      icon: Icons.storefront_outlined,
      selectedIcon: Icons.storefront,
      label: 'Storefront',
      description: 'Browse and shop as a customer',
      path: '/app',
    ),
    (
      icon: Icons.inventory_2_outlined,
      selectedIcon: Icons.inventory_2,
      label: 'Products',
      description: 'Manage your jewellery range',
      path: '/owner/products',
    ),
    (
      icon: Icons.shopping_bag_outlined,
      selectedIcon: Icons.shopping_bag,
      label: 'Orders',
      description: 'Review and fulfil purchases',
      path: '/owner/orders',
    ),
  ];

  static const List<
    ({
      String group,
      List<
        ({
          String path,
          IconData icon,
          IconData selectedIcon,
          String label,
          String description,
          String permScreen,
        })
      >
      items,
    })
  >
  modules = [
    (
      group: 'STOCK MANAGEMENT',
      items: [
        (
          path: '/owner/masters',
          icon: Icons.dataset_outlined,
          selectedIcon: Icons.dataset,
          label: 'Master Data Hub',
          description: 'Purity, Floor, HSN, Metal, Item, Design...',
          permScreen: 'masters',
        ),
        (
          path: '/owner/products',
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2,
          label: 'Stock / Inventory',
          description: 'Manage stock, batches & reservations',
          permScreen: 'products',
        ),
        (
          path: '/owner/products/new',
          icon: Icons.add_box_outlined,
          selectedIcon: Icons.add_box,
          label: 'Add Stock / Product',
          description: '2-column dashboard entry with auto-SKU & batches',
          permScreen: 'products',
        ),
        (
          path: '/owner/gold-rate',
          icon: Icons.currency_rupee,
          selectedIcon: Icons.currency_rupee,
          label: 'Daily Metal Rates',
          description: 'Per-metal & purity daily bullion rates',
          permScreen: 'gold_rate',
        ),
      ],
    ),
    (
      group: 'CUSTOMER ORDER MANAGEMENT',
      items: [
        (
          path: '/owner/orders',
          icon: Icons.shopping_bag_outlined,
          selectedIcon: Icons.shopping_bag,
          label: 'Orders & Reservations',
          description: 'Fixed/Custom rate lock & due tracking',
          permScreen: 'orders',
        ),
        (
          path: '/owner/order-review',
          icon: Icons.fact_check_outlined,
          selectedIcon: Icons.fact_check,
          label: 'Order & Custom Review',
          description: 'Review custom designs & accept orders',
          permScreen: 'orders',
        ),
        (
          path: '/owner/customers',
          icon: Icons.people_outline,
          selectedIcon: Icons.people,
          label: 'Customers / B2B',
          description: 'Retailers, VIPs & OTP customer accounts',
          permScreen: 'customers',
        ),
      ],
    ),
    (
      group: 'BILLING MANAGEMENT',
      items: [
        (
          path: '/owner/billing',
          icon: Icons.point_of_sale_outlined,
          selectedIcon: Icons.point_of_sale,
          label: 'Main Billing / POS',
          description: 'Order & SKU billing, split payments',
          permScreen: 'billing',
        ),
        (
          path: '/owner/billing/due-payments',
          icon: Icons.payments_outlined,
          selectedIcon: Icons.payments,
          label: 'Due Payments',
          description: 'Collect payments & view audit trail',
          permScreen: 'billing',
        ),
        (
          path: '/owner/billing/returns',
          icon: Icons.assignment_return_outlined,
          selectedIcon: Icons.assignment_return,
          label: 'Sales Returns',
          description: 'Restock returns & credit notes',
          permScreen: 'returns',
        ),
        (
          path: '/owner/billing/history',
          icon: Icons.receipt_long_outlined,
          selectedIcon: Icons.receipt_long,
          label: 'Billing History',
          description: 'All GST tax invoices & receipts',
          permScreen: 'billing',
        ),
      ],
    ),
    (
      group: 'WORKSHOP MANAGEMENT',
      items: [
        (
          path: '/owner/workshop',
          icon: Icons.precision_manufacturing_outlined,
          selectedIcon: Icons.precision_manufacturing,
          label: 'Workshop Orders',
          description: 'Material dispatch & custom lots',
          permScreen: 'workshop',
        ),
        (
          path: '/owner/workshop/consumption',
          icon: Icons.scale_outlined,
          selectedIcon: Icons.scale,
          label: 'Workshop Consumption',
          description: 'Partial receipts & tare/stone tracking',
          permScreen: 'workshop',
        ),
        (
          path: '/owner/kaarigars',
          icon: Icons.handyman_outlined,
          selectedIcon: Icons.handyman,
          label: 'Kaarigars & Wages',
          description: 'Artisans directory & payments',
          permScreen: 'workshop',
        ),
      ],
    ),
    (
      group: 'FULFILMENT & SHIPPING',
      items: [
        (
          path: '/owner/transport-create',
          icon: Icons.add_box_outlined,
          selectedIcon: Icons.add_box,
          label: 'Create Transport',
          description: 'Create transport records after billing',
          permScreen: 'orders',
        ),
        (
          path: '/owner/transport-stocks',
          icon: Icons.local_shipping_outlined,
          selectedIcon: Icons.local_shipping,
          label: 'Shipment Tracking',
          description: 'Online orders & reservations in transit',
          permScreen: 'orders',
        ),
        (
          path: '/owner/packing-shipping',
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2,
          label: 'Packing & Dispatch',
          description: 'Pack items, assign carriers, print labels',
          permScreen: 'orders',
        ),
        (
          path: '/owner/delivery-options',
          icon: Icons.delivery_dining_outlined,
          selectedIcon: Icons.delivery_dining,
          label: 'Delivery Options',
          description: 'Standard/Express/Priority ETAs & fees',
          permScreen: 'orders',
        ),
      ],
    ),
    (
      group: 'REPORT MANAGEMENT',
      items: [
        (
          path: '/owner/reports',
          icon: Icons.analytics_outlined,
          selectedIcon: Icons.analytics,
          label: 'Analytics & Reports',
          description: '9 Dashboard Excel (.xlsx) & PDF reports',
          permScreen: 'reports',
        ),
      ],
    ),
    (
      group: 'COMPANY MANAGEMENT',
      items: [
        (
          path: '/owner/company',
          icon: Icons.business_outlined,
          selectedIcon: Icons.business,
          label: 'Company Profile & Terms',
          description: 'Branding, GSTIN, Bank & Invoice T&C',
          permScreen: 'company',
        ),
        (
          path: '/owner/staff',
          icon: Icons.badge_outlined,
          selectedIcon: Icons.badge,
          label: 'Staff & Permissions',
          description: 'OTP logins & per-screen CRUD matrix',
          permScreen: 'staff',
        ),
        (
          path: '/owner/company/sku',
          icon: Icons.qr_code_2_outlined,
          selectedIcon: Icons.qr_code_2,
          label: 'SKU & Batch Settings',
          description: 'Numeric/alphanumeric auto-generators',
          permScreen: 'sku_settings',
        ),
        (
          path: '/owner/invoices',
          icon: Icons.description_outlined,
          selectedIcon: Icons.description,
          label: 'Invoice Studio',
          description: 'Universal invoice creation & layouts',
          permScreen: 'invoices',
        ),
      ],
    ),
  ];

  /// The SPEC-18 storefront CMS pages.
  static const List<
    ({
      String path,
      IconData icon,
      IconData selectedIcon,
      String label,
      String description,
    })
  >
  storefront = [
    (
      path: '/owner/categories',
      icon: Icons.menu_open_outlined,
      selectedIcon: Icons.menu_open,
      label: 'Categories & Menu',
      description: 'Labels, order and visibility',
    ),
    (
      path: '/owner/collections',
      icon: Icons.grid_view_outlined,
      selectedIcon: Icons.grid_view,
      label: 'Collections',
      description: 'Tiles, images and products',
    ),
    (
      path: '/owner/home-builder',
      icon: Icons.dashboard_customize_outlined,
      selectedIcon: Icons.dashboard_customize,
      label: 'Home Builder',
      description: 'Sections and hero slides',
    ),
    (
      path: '/owner/coupons',
      icon: Icons.local_offer_outlined,
      selectedIcon: Icons.local_offer,
      label: 'Coupons',
      description: 'Codes, limits and validity',
    ),
    (
      path: '/owner/gold-rate',
      icon: Icons.monetization_on_outlined,
      selectedIcon: Icons.monetization_on,
      label: 'Gold rate',
      description: 'Daily rates and estimates',
    ),
    (
      path: '/owner/masters',
      icon: Icons.dataset_outlined,
      selectedIcon: Icons.dataset,
      label: 'Master Data Hub',
      description: 'HSN, Metals, Purities, Vaults & Stones',
    ),
    (
      path: '/owner/customers',
      icon: Icons.people_outline,
      selectedIcon: Icons.people,
      label: 'B2B Retailers',
      description: 'Verified jeweller onboarding & terms',
    ),
    (
      path: '/owner/reports',
      icon: Icons.analytics_outlined,
      selectedIcon: Icons.analytics,
      label: 'Reports & Analytics',
      description: 'Stock valuation, stage-wise orders & velocity',
    ),
    (
      path: '/owner/staff',
      icon: Icons.badge_outlined,
      selectedIcon: Icons.badge,
      label: 'Staff Management (RBAC)',
      description: 'Owner, Accountant, Sales & Workshop roles',
    ),
    (
      path: '/owner/kaarigars',
      icon: Icons.handyman_outlined,
      selectedIcon: Icons.handyman,
      label: 'Kaarigar Workshop',
      description: 'Artisans, jobs, OTP portal & payments',
    ),
  ];

  @override
  State<OwnerShell> createState() => _OwnerShellState();
}

class _OwnerShellState extends State<OwnerShell> {
  final GlobalKey _contentKey = GlobalKey();
  bool _sidebarCollapsed = false;

  Widget get child => KeyedSubtree(key: _contentKey, child: widget.child);
  String get currentLocation => widget.currentLocation;

  int _selectedMobileIndex(List<_OwnerDestination> availableDestinations) {
    if (currentLocation == '/owner') return 0;
    if (currentLocation.startsWith('/owner/products')) {
      return availableDestinations.indexWhere(
        (destination) => destination.path == '/owner/products',
      );
    }
    if (currentLocation.startsWith('/owner/orders')) {
      return availableDestinations.indexWhere(
        (destination) => destination.path == '/owner/orders',
      );
    }
    return availableDestinations.length; // 'More'
  }

  void _onSelect(
    BuildContext context,
    int index,
    List<_OwnerDestination> availableDestinations,
  ) {
    if (index >= availableDestinations.length) {
      _showMoreSheet(context, currentLocation);
      return;
    }
    context.go(availableDestinations[index].path);
  }

  /// Phone entry point for the six storefront pages, plus settings and
  /// sign-out so the bottom bar never needs a fourth tab for either.
  static void _showMoreSheet(BuildContext context, String currentLocation) {
    final rootContext = context;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            children: [
              for (final item in OwnerShell.storefront)
                _OwnerMenuItem(
                  icon: item.icon,
                  selectedIcon: item.selectedIcon,
                  label: item.label,
                  description: item.description,
                  selected: currentLocation.startsWith(item.path),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    rootContext.go(item.path);
                  },
                ),
              const Divider(height: 24),
              _OwnerMenuItem(
                icon: Icons.settings_outlined,
                selectedIcon: Icons.settings,
                label: 'Shop settings',
                description: 'Account and notifications',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  rootContext.go('/owner/settings');
                },
              ),
              _OwnerMenuItem(
                icon: Icons.logout_outlined,
                selectedIcon: Icons.logout_rounded,
                label: 'Sign out',
                description: 'Leave dashboard',
                destructive: true,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  confirmSignOut(rootContext);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  String get _currentTitle {
    if (currentLocation == '/owner') return 'Dashboard Overview';
    if (currentLocation.startsWith('/owner/settings'))
      return 'Shop Settings & Account';
    if (currentLocation.startsWith('/owner/notifications'))
      return 'Notifications';
    for (final mod in OwnerShell.modules) {
      for (final item in mod.items) {
        if (item.path == currentLocation) return item.label;
      }
    }
    for (final item in OwnerShell.storefront) {
      if (currentLocation.startsWith(item.path)) return item.label;
    }
    if (currentLocation.startsWith('/owner/products'))
      return 'Stock / Inventory';
    if (currentLocation.startsWith('/owner/orders'))
      return 'Orders & Reservations';
    if (currentLocation.startsWith('/owner/customers'))
      return 'Customers / B2B';
    if (currentLocation.startsWith('/owner/billing'))
      return 'Billing Management';
    if (currentLocation.startsWith('/owner/workshop'))
      return 'Workshop Management';
    if (currentLocation.startsWith('/owner/company'))
      return 'Company Management';
    return 'ERP Console';
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final erp = context.watch<ErpStore?>();
    final canViewStorefront =
        erp?.canAccess(
          isOwner: auth.role == UserRole.owner,
          screen: 'storefront',
        ) ??
        false;
    final visibleDestinations = OwnerShell.destinations
        .where((destination) => destination.path != '/app' || canViewStorefront)
        .toList();

    final showSideNav = Responsive.shouldShowSideNav(context);
    final topBar = _OwnerTopHeader(
      pageTitle: _currentTitle,
      currentLocation: currentLocation,
      showSidebarToggle: showSideNav,
      sidebarCollapsed: _sidebarCollapsed,
      onToggleSidebar: () =>
          setState(() => _sidebarCollapsed = !_sidebarCollapsed),
      onNavigate: (path) => context.go(path),
      onSignOut: () => confirmSignOut(context),
    );

    if (showSideNav) {
      return Scaffold(
        body: Row(
          children: [
            _OwnerMenu(
              currentLocation: currentLocation,
              canViewStorefront: canViewStorefront,
              collapsed: _sidebarCollapsed,
              onToggleCollapsed: () =>
                  setState(() => _sidebarCollapsed = !_sidebarCollapsed),
              onNavigate: (path) => context.go(path),
              onSettings: () => context.go('/owner/settings'),
              onSignOut: () => confirmSignOut(context),
            ),
            const VerticalDivider(
              width: 1,
              thickness: 1,
              color: AppPalette.divider,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  topBar,
                  const _DbSyncBanner(),
                  _OwnerRealtimeAlertBanner(onNavigate: (path) => context.go(path)),
                  Expanded(
                    child: MediaQuery.removePadding(
                      context: context,
                      removeTop: true,
                      child: child,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          topBar,
          const _DbSyncBanner(),
          _OwnerRealtimeAlertBanner(onNavigate: (path) => context.go(path)),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: child,
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedMobileIndex(visibleDestinations),
        onDestinationSelected: (index) =>
            _onSelect(context, index, visibleDestinations),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          for (final d in visibleDestinations)
            NavigationDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.selectedIcon),
              label: d.label,
            ),
          const NavigationDestination(
            icon: Icon(Icons.more_horiz),
            selectedIcon: Icon(Icons.more_horiz),
            label: 'More',
          ),
        ],
      ),
    );
  }
}

class _OwnerMenu extends StatefulWidget {
  const _OwnerMenu({
    required this.currentLocation,
    required this.canViewStorefront,
    required this.onNavigate,
    required this.onSettings,
    required this.onSignOut,
    this.collapsed = false,
    this.onToggleCollapsed,
  });

  final String currentLocation;
  final bool canViewStorefront;
  final ValueChanged<String> onNavigate;
  final VoidCallback onSettings;
  final VoidCallback onSignOut;
  final bool collapsed;
  final VoidCallback? onToggleCollapsed;

  @override
  State<_OwnerMenu> createState() => _OwnerMenuState();
}

class _OwnerMenuState extends State<_OwnerMenu> {
  final Set<String> _collapsedGroups = {};

  void _toggleGroup(String group) {
    setState(() {
      if (_collapsedGroups.contains(group)) {
        _collapsedGroups.remove(group);
      } else {
        _collapsedGroups.add(group);
      }
    });
  }

  void _openQuickCreateMenu(BuildContext context) {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    final box = context.findRenderObject() as RenderBox?;
    final offset = (box != null && overlay != null)
        ? box.localToGlobal(Offset(widget.collapsed ? 64 : 18, 96), ancestor: overlay)
        : const Offset(40, 120);
    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(offset.dx, offset.dy, offset.dx + 220, offset.dy + 200),
      items: const [
        PopupMenuItem(
          value: '/owner/products',
          child: Row(children: [
            Icon(Icons.inventory_2_outlined, size: 18),
            SizedBox(width: 10),
            Text('Add Stock / Product'),
          ]),
        ),
        PopupMenuItem(
          value: '/owner/workshop',
          child: Row(children: [
            Icon(Icons.construction_outlined, size: 18),
            SizedBox(width: 10),
            Text('New Workshop Order'),
          ]),
        ),
        PopupMenuItem(
          value: '/owner/orders',
          child: Row(children: [
            Icon(Icons.receipt_long_outlined, size: 18),
            SizedBox(width: 10),
            Text('Manage Orders'),
          ]),
        ),
        PopupMenuItem(
          value: '/owner/customers',
          child: Row(children: [
            Icon(Icons.person_add_outlined, size: 18),
            SizedBox(width: 10),
            Text('Add Customer'),
          ]),
        ),
        PopupMenuItem(
          value: '/owner/billing',
          child: Row(children: [
            Icon(Icons.point_of_sale_outlined, size: 18),
            SizedBox(width: 10),
            Text('New Bill / Invoice'),
          ]),
        ),
      ],
    ).then((path) {
      if (path != null) widget.onNavigate(path);
    });
  }

  Widget _groupHeader(String title) {
    final isGroupCollapsed = _collapsedGroups.contains(title);
    return InkWell(
      onTap: () => _toggleGroup(title),
      borderRadius: AppRadius.allSm,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.overline.copyWith(
                  color: AppPalette.textHint,
                  letterSpacing: 1.4,
                ),
              ),
            ),
            Icon(
              isGroupCollapsed
                  ? Icons.keyboard_arrow_right_rounded
                  : Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: AppPalette.textHint,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final collapsed = widget.collapsed;
    final width = collapsed ? 76.0 : Responsive.sideNavWidth(context);
    final currentLocation = widget.currentLocation;
    final canViewStorefront = widget.canViewStorefront;
    final onNavigate = widget.onNavigate;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: width,
      child: ColoredBox(
        color: scheme.surface,
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              collapsed ? 10 : 16,
              14,
              collapsed ? 10 : 12,
              14,
            ),
            child: Column(
              crossAxisAlignment: collapsed
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: [
                if (collapsed)
                  Tooltip(
                    message: 'Expand sidebar',
                    child: InkWell(
                      onTap: widget.onToggleCollapsed,
                      borderRadius: AppRadius.allMd,
                      child: Container(
                        height: 44,
                        width: 44,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF140F0B), Color(0xFF2B221B)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: AppRadius.allMd,
                          border: Border.all(
                            color: const Color(0xFFB08D57)
                                .withValues(alpha: 0.45),
                          ),
                        ),
                        child: const Icon(
                          Icons.diamond_outlined,
                          color: Color(0xFFB08D57),
                          size: 20,
                        ),
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF140F0B), Color(0xFF2B221B)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: AppRadius.allLg,
                      border: Border.all(
                        color: const Color(0xFFB08D57).withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          height: 40,
                          width: 40,
                          decoration: BoxDecoration(
                            color: const Color(0xFFB08D57)
                                .withValues(alpha: .16),
                            borderRadius: AppRadius.allMd,
                          ),
                          child: const Icon(
                            Icons.diamond_outlined,
                            color: Color(0xFFB08D57),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (context
                                            .watch<BusinessConfigProvider?>()
                                            ?.config
                                            .name ??
                                        'Ornamenta')
                                    .toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.3,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'ERP WORKSPACE',
                                style: TextStyle(
                                  color: Color(0xFFB08D57),
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                // Quick "+ Create" button matching the reference workspace layout
                if (collapsed)
                  Tooltip(
                    message: 'Quick Create',
                    child: SizedBox(
                      height: 40,
                      width: 44,
                      child: OutlinedButton(
                        onPressed: () => _openQuickCreateMenu(context),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          side: const BorderSide(color: AppPalette.divider),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadius.allMd,
                          ),
                        ),
                        child: const Icon(
                          Icons.add_circle_outline_rounded,
                          size: 20,
                          color: AppPalette.textPrimary,
                        ),
                      ),
                    ),
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    height: 40,
                    child: OutlinedButton.icon(
                      onPressed: () => _openQuickCreateMenu(context),
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                      label: const Text(
                        'Create',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      style: OutlinedButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        foregroundColor: AppPalette.textPrimary,
                        backgroundColor: AppPalette.surfaceMuted,
                        side: const BorderSide(color: AppPalette.divider),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.allMd,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      if (!collapsed) _groupHeader('WORKSPACE'),
                      if (collapsed || !_collapsedGroups.contains('WORKSPACE')) ...[
                        _OwnerMenuItem(
                          icon: Icons.dashboard_outlined,
                          selectedIcon: Icons.dashboard,
                          label: 'Dashboard Overview',
                          description: 'Storefront & ERP KPIs',
                          collapsed: collapsed,
                          selected: currentLocation == '/owner',
                          onTap: () => onNavigate('/owner'),
                        ),
                        if (canViewStorefront)
                          _OwnerMenuItem(
                            icon: Icons.storefront_outlined,
                            selectedIcon: Icons.storefront,
                            label: 'Storefront',
                            description: 'Browse and shop as a customer',
                            collapsed: collapsed,
                            selected: currentLocation == '/app',
                            onTap: () => onNavigate('/app'),
                          ),
                      ],
                      for (final mod in OwnerShell.modules) ...[
                        if (!collapsed) ...[
                          const SizedBox(height: 12),
                          _groupHeader(mod.group),
                        ] else
                          const SizedBox(height: 6),
                        if (collapsed || !_collapsedGroups.contains(mod.group))
                          for (final item in mod.items)
                            _OwnerMenuItem(
                              icon: item.icon,
                              selectedIcon: item.selectedIcon,
                              label: item.label,
                              description: item.description,
                              collapsed: collapsed,
                              selected: item.path == '/owner/products'
                                  ? currentLocation == '/owner/products'
                                  : (item.path == '/owner/billing'
                                        ? currentLocation == '/owner/billing'
                                        : (item.path == '/owner/workshop'
                                              ? currentLocation ==
                                                    '/owner/workshop'
                                              : (item.path == '/owner/company'
                                                    ? currentLocation ==
                                                          '/owner/company'
                                                    : currentLocation.startsWith(
                                                        item.path,
                                                      )))),
                              onTap: () => onNavigate(item.path),
                            ),
                      ],
                      if (!collapsed) ...[
                        const SizedBox(height: 12),
                        _groupHeader('STOREFRONT CMS'),
                      ] else
                        const SizedBox(height: 6),
                      if (collapsed || !_collapsedGroups.contains('STOREFRONT CMS'))
                        for (final item in OwnerShell.storefront.take(5))
                          _OwnerMenuItem(
                            icon: item.icon,
                            selectedIcon: item.selectedIcon,
                            label: item.label,
                            description: item.description,
                            collapsed: collapsed,
                            selected: currentLocation.startsWith(item.path),
                            onTap: () => onNavigate(item.path),
                          ),
                    ],
                  ),
                ),
                const Divider(height: 20),
                _OwnerMenuItem(
                  icon: Icons.settings_outlined,
                  selectedIcon: Icons.settings,
                  label: 'Shop settings',
                  description: 'Account and notifications',
                  collapsed: collapsed,
                  selected: currentLocation.startsWith('/owner/settings'),
                  onTap: widget.onSettings,
                ),
                _OwnerMenuItem(
                  icon: Icons.logout_outlined,
                  selectedIcon: Icons.logout_rounded,
                  label: 'Sign out',
                  description: 'Leave dashboard',
                  collapsed: collapsed,
                  onTap: widget.onSignOut,
                  destructive: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OwnerMenuItem extends StatelessWidget {
  const _OwnerMenuItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.description,
    required this.onTap,
    this.selected = false,
    this.destructive = false,
    this.collapsed = false,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final String description;
  final VoidCallback onTap;
  final bool selected;
  final bool destructive;
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final foreground = destructive
        ? const Color(0xFF8A4943)
        : selected
        ? AppPalette.textPrimary
        : AppPalette.textSecondary;
    final tile = Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Material(
        color: selected ? const Color(0xFFF3EFE7) : Colors.transparent,
        borderRadius: AppRadius.allMd,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.allMd,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: collapsed ? 0 : 10,
              vertical: 8,
            ),
            child: collapsed
                ? Center(
                    child: Container(
                      height: 38,
                      width: 38,
                      decoration: BoxDecoration(
                        color: selected
                            ? Colors.white
                            : AppPalette.surfaceMuted,
                        borderRadius: AppRadius.allSm,
                      ),
                      child: Icon(
                        selected ? selectedIcon : icon,
                        size: 19,
                        color: foreground,
                      ),
                    ),
                  )
                : Row(
                    children: [
                      Container(
                        height: 36,
                        width: 36,
                        decoration: BoxDecoration(
                          color: selected
                              ? Colors.white
                              : AppPalette.surfaceMuted,
                          borderRadius: AppRadius.allSm,
                        ),
                        child: Icon(
                          selected ? selectedIcon : icon,
                          size: 18,
                          color: foreground,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.label.copyWith(
                                color: foreground,
                                letterSpacing: 0,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              description,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption
                                  .copyWith(fontSize: 10.5),
                            ),
                          ],
                        ),
                      ),
                      if (selected)
                        const Icon(
                          Icons.chevron_right,
                          size: 16,
                          color: AppPalette.goldDark,
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
    return collapsed ? Tooltip(message: label, child: tile) : tile;
  }
}

/// Persistent top header rendered above every screen inside [OwnerShell]
/// so navigation, showroom context, and the logged-in person's name remain
/// identical across every module and screen.
/// Persistent, unmissable notice that the most recent write did not reach
/// PostgreSQL.
///
/// Before this existed a failed save looked exactly like a successful one:
/// the record showed up in the UI, vanished on refresh, and nothing ever said
/// why. The console now keeps saying so until a later write succeeds.
class _DbSyncBanner extends StatelessWidget {
  const _DbSyncBanner();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore?>();
    return ListenableBuilder(
      // Preferences saves fail independently of the CMS row, so both
      // listenables drive the same banner.
      listenable: UserPrefsStore.instance,
      builder: (context, _) {
        final error =
            store?.lastSyncError ??
            store?.lastPersistError ??
            UserPrefsStore.instance.lastError;
        if (error == null || error.isEmpty) return const SizedBox.shrink();

        return Material(
          color: const Color(0xFFB3261E),
          child: LayoutBuilder(
            builder: (context, constraints) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              child: Row(
                children: [
                  const Icon(
                    Icons.cloud_off_outlined,
                    color: Colors.white,
                    size: 17,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      error,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (constraints.maxWidth >= 320) ...[
                    const SizedBox(width: 12),
                    Text(
                      'ACTION NEEDED',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .85),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .6,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _OwnerTopHeader extends StatelessWidget {
  const _OwnerTopHeader({
    required this.pageTitle,
    required this.currentLocation,
    required this.onNavigate,
    required this.onSignOut,
    this.showSidebarToggle = false,
    this.sidebarCollapsed = false,
    this.onToggleSidebar,
  });

  final String pageTitle;
  final String currentLocation;
  final ValueChanged<String> onNavigate;
  final VoidCallback onSignOut;
  final bool showSidebarToggle;
  final bool sidebarCollapsed;
  final VoidCallback? onToggleSidebar;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider?>();
    final erp = context.watch<ErpStore?>();
    final store = context.watch<CommerceStore?>();
    final realtime = Provider.of<RealtimeSocketService?>(context);
    final user = auth?.user;
    final companyName = erp?.companySettings.companyName.trim() ?? '';
    final personName = (user?.name.trim().isNotEmpty == true)
        ? user!.name.trim()
        : ((user?.phone.trim().isNotEmpty == true)
              ? user!.phone.trim()
              : 'Account');
    final unread = store?.unreadCount(user?.id ?? 'owner', isOwner: true) ?? 0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableW = constraints.maxWidth;
        final compactHeader = availableW < 540;
        final veryTight = availableW < 360;

        return ColoredBox(
          color: Theme.of(context).colorScheme.surface,
          child: SafeArea(
            bottom: false,
            child: Container(
              height: 56,
              padding: EdgeInsets.symmetric(horizontal: compactHeader ? 10 : 18),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: const Border(
                  bottom: BorderSide(color: AppPalette.divider),
                ),
              ),
              child: Row(
            children: [
              if (showSidebarToggle && onToggleSidebar != null) ...[
                IconButton(
                  tooltip:
                      sidebarCollapsed ? 'Expand menu' : 'Collapse menu',
                  visualDensity: VisualDensity.compact,
                  onPressed: onToggleSidebar,
                  icon: Icon(
                    sidebarCollapsed
                        ? Icons.keyboard_double_arrow_right_rounded
                        : Icons.keyboard_double_arrow_left_rounded,
                    size: 20,
                    color: AppPalette.textSecondary,
                  ),
                ),
                const SizedBox(width: 4),
              ],
              if (!compactHeader && companyName.isNotEmpty) ...[
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 200),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF6EE),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFD8C39A)),
                    ),
                    child: Text(
                      companyName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF380B13),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  pageTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compactHeader ? 14 : 15,
                    fontWeight: FontWeight.w700,
                    color: AppPalette.textPrimary,
                  ),
                ),
              ),
              if (!veryTight && realtime != null) ...[
                _RealtimeStatusBadge(status: realtime.status),
                SizedBox(width: compactHeader ? 4 : 8),
              ],
              IconButton(
                tooltip: 'Notifications',
                padding: veryTight ? EdgeInsets.zero : null,
                constraints: veryTight
                    ? const BoxConstraints.tightFor(width: 34, height: 34)
                    : null,
                onPressed: () => onNavigate('/owner/notifications'),
                icon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text('$unread'),
                  backgroundColor: Colors.redAccent,
                  child: const Icon(Icons.notifications_outlined, size: 20),
                ),
              ),
              SizedBox(width: veryTight ? 2 : 6),
              PopupMenuButton<String>(
                tooltip: 'Logged-in account & shop settings',
                offset: const Offset(0, 44),
                onSelected: (value) {
                  if (value == 'settings') onNavigate('/owner/settings');
                  if (value == 'company') onNavigate('/owner/company');
                  if (value == 'notifications')
                    onNavigate('/owner/notifications');
                  if (value == 'signout') onSignOut();
                },
                itemBuilder: (ctx) => [
                  const PopupMenuItem(
                    value: 'settings',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.manage_accounts_outlined, size: 18),
                      title: Text('Shop Settings & Account'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'company',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.business_outlined, size: 18),
                      title: Text('Company Profile & Terms'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'notifications',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.notifications_outlined, size: 18),
                      title: Text('Notifications'),
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'signout',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.logout_outlined,
                        size: 18,
                        color: Colors.redAccent,
                      ),
                      title: Text(
                        'Sign Out',
                        style: TextStyle(color: Colors.redAccent),
                      ),
                    ),
                  ),
                ],
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: compactHeader ? 6 : 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: currentLocation.startsWith('/owner/settings')
                        ? const Color(0xFFF3EFE7)
                        : AppPalette.surfaceMuted,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppPalette.divider),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 13,
                        backgroundColor: const Color(0xFF380B13),
                        child: Text(
                          user?.initials ?? 'U',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFD8C39A),
                          ),
                        ),
                      ),
                      if (!compactHeader) ...[
                        const SizedBox(width: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 160),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                personName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppPalette.textPrimary,
                                ),
                              ),
                              if (user != null)
                                Text(
                                  user.role.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: AppPalette.textMuted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      if (!veryTight) ...[
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.arrow_drop_down,
                          size: 18,
                          color: AppPalette.textSecondary,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
          ),
        );
      },
    );
  }
}

class _RealtimeStatusBadge extends StatelessWidget {
  const _RealtimeStatusBadge({required this.status});

  final RealtimeConnectionStatus status;

  @override
  Widget build(BuildContext context) {
    final (Color dot, Color bg, Color fg, String label, String tooltip) =
        switch (status) {
          RealtimeConnectionStatus.connected => (
            const Color(0xFF15803D),
            const Color(0xFFF0FDF4),
            const Color(0xFF166534),
            'Live',
            'WebSocket connected (/api/v1/realtime)',
          ),
          RealtimeConnectionStatus.connecting => (
            const Color(0xFFD97706),
            const Color(0xFFFFFBEB),
            const Color(0xFF92400E),
            'Connecting',
            'WebSocket connecting / reconnecting...',
          ),
          RealtimeConnectionStatus.disconnected => (
            const Color(0xFFDC2626),
            const Color(0xFFFEF2F2),
            const Color(0xFF991B1B),
            'Offline',
            'WebSocket disconnected',
          ),
        };
    return Tooltip(
      message: tooltip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: dot.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, size: 7, color: dot),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OwnerRealtimeAlertBanner extends StatefulWidget {
  const _OwnerRealtimeAlertBanner({required this.onNavigate});

  final ValueChanged<String> onNavigate;

  @override
  State<_OwnerRealtimeAlertBanner> createState() =>
      _OwnerRealtimeAlertBannerState();
}

class _OwnerRealtimeAlertBannerState extends State<_OwnerRealtimeAlertBanner> {
  StreamSubscription<Map<String, dynamic>>? _sub;
  Timer? _dismissTimer;
  ({String title, String body, String route})? _alert;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sub != null) return;
    RealtimeSocketService? realtime;
    try {
      realtime = Provider.of<RealtimeSocketService?>(context, listen: false);
    } on ProviderNotFoundException {
      realtime = null;
    }
    if (realtime == null) return;
    _sub = realtime.events.listen(_handleRealtimeEvent);
  }

  void _handleRealtimeEvent(Map<String, dynamic> event) {
    if (!mounted) return;
    final type = event['type']?.toString();
    final payload = event['payload'];
    if (type == null || payload is! Map) return;

    ({String title, String body, String route})? next;
    switch (type) {
      case 'workshop.order.status.updated':
        final order = payload['order'];
        if (order is! Map) return;
        final status = (order['status'] ?? '').toString();
        final number = (order['orderNumber'] ?? 'Workshop order').toString();
        final kaarigar = (order['kaarigarName'] ?? 'Kaarigar').toString();
        final statusLabel = switch (status) {
          'in_progress' || 'inprogress' => 'accepted & started',
          'partially_delivered' || 'partiallydelivered' => 'partially delivered',
          'redesigning' => 'marked for rework',
          'consumed' || 'settled' || 'delivered' => 'completed',
          'cancelled' => 'cancelled',
          _ => 'updated ($status)',
        };
        next = (
          title: status == 'in_progress' || status == 'inprogress'
              ? 'Kaarigar accepted workshop order'
              : 'Workshop order $statusLabel',
          body: '$kaarigar $statusLabel $number',
          route: '/owner/workshop',
        );
        break;
      case 'workshop.order.consumed':
        final order = payload['order'];
        if (order is! Map) return;
        final number = (order['orderNumber'] ?? 'Workshop order').toString();
        final kaarigar = (order['kaarigarName'] ?? 'Kaarigar').toString();
        next = (
          title: 'Consumption recorded',
          body: '$kaarigar logged production on $number',
          route: '/owner/workshop',
        );
        break;
      case 'erp.custom_order.created':
      case 'erp.custom_order.updated':
        final co = payload['customOrder'];
        if (co is! Map) return;
        next = (
          title: type == 'erp.custom_order.created'
              ? 'New custom order request'
              : 'Custom order updated',
          body:
              '${co['customOrderNumber'] ?? 'Custom order'} · ${co['customerName'] ?? 'Customer'}',
          route: '/owner/order-review',
        );
        break;
      case 'erp.customer_order.created':
        final ord = payload['order'];
        if (ord is! Map) return;
        next = (
          title: 'New customer order',
          body:
              '${ord['orderNumber'] ?? 'Order'} · ${ord['customerName'] ?? 'Customer'}',
          route: '/owner/order-review',
        );
        break;
      case 'order.created':
        next = (
          title: 'New customer order received',
          body: 'Order ${payload['orderNumber'] ?? payload['orderId'] ?? ''}',
          route: '/owner/order-review',
        );
        break;
      case 'erp.delivery.due_alert':
        final alerts = payload['alerts'];
        if (alerts is! List || alerts.isEmpty) return;
        final first = alerts.first;
        if (first is! Map) return;
        final more = alerts.length > 1 ? ' (+${alerts.length - 1} more)' : '';
        next = (
          title: (first['title'] ?? 'Delivery schedule alert').toString(),
          body: '${first['body'] ?? ''}$more',
          route: (first['route'] ?? '/owner/workshop').toString(),
        );
        break;
      default:
        return;
    }

    _dismissTimer?.cancel();
    setState(() => _alert = next);
    _dismissTimer = Timer(const Duration(seconds: 12), () {
      if (mounted) setState(() => _alert = null);
    });
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final alert = _alert;
    if (alert == null) return const SizedBox.shrink();

    return Material(
      color: const Color(0xFFFAF3E4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFD8C39A))),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.notifications_active_outlined,
              size: 18,
              color: Color(0xFF380B13),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${alert.title} — ${alert.body}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF282019),
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                final route = alert.route;
                setState(() => _alert = null);
                widget.onNavigate(route);
              },
              child: const Text('View'),
            ),
            IconButton(
              tooltip: 'Dismiss alert',
              icon: const Icon(Icons.close, size: 17),
              onPressed: () => setState(() => _alert = null),
            ),
          ],
        ),
      ),
    );
  }
}
