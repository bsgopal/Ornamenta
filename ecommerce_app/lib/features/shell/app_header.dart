import 'dart:async';

import 'package:flutter/material.dart';
import 'package:common_widgets/common_widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/models/user.dart';
import '../../core/navigation/keyboard_hooks.dart';
import '../../core/navigation/menu_data.dart';
import '../../core/navigation/nav_helpers.dart';
import '../../core/store/commerce_store.dart';
import '../../core/store/erp_store.dart';
import '../auth/providers/auth_provider.dart';
import '../config/providers/business_config_provider.dart';
import '../home/home_tokens.dart';
import '../mini_cart/mini_cart_drawer.dart';
import '../search/search_overlay.dart';

/// Storefront header (architecture Â§5.2).
///
/// * compact  (< 1200)  - menu, brand, account, shop return and cart
/// * expanded (1200+)   â€” logo Â· horizontal nav with hover panels Â· right cluster
class AppHeader extends StatefulWidget {
  const AppHeader({
    super.key,
    required this.onMenu,
    this.showSubNav = true,
  });

  final VoidCallback onMenu;
  final bool showSubNav;

  @override
  State<AppHeader> createState() => _AppHeaderState();
}

class _AppHeaderState extends State<AppHeader> {
  final LayerLink _anchorLink = LayerLink();
  final OverlayPortalController _panelController = OverlayPortalController();

  NavMenu? _openMenu;
  Timer? _closeTimer;
  LocalHistoryEntry? _panelHistory;

  bool get _canHover =>
      MediaQuery.sizeOf(context).width >= Responsive.tabletMax;

  void _openPanel(NavMenu menu) {
    if (!_canHover || !menu.hasPanel) return;
    _closeTimer?.cancel();
    if (_openMenu == null) {
      _panelController.show();
      // System back closes the panel before leaving the route (§16.4).
      final route = ModalRoute.of(context);
      if (route != null) {
        _panelHistory = LocalHistoryEntry(onRemove: _handlePanelHistoryRemoved);
        route.addLocalHistoryEntry(_panelHistory!);
      }
      activeEscapeHandler = _closePanelNow;
    }
    setState(() => _openMenu = menu);
  }

  void _scheduleClose() {
    _closeTimer?.cancel();
    _closeTimer = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      _panelController.hide();
      setState(() => _openMenu = null);
      _removePanelHistory();
      activeEscapeHandler = null;
    });
  }

  void _closePanelNow() {
    _closeTimer?.cancel();
    _panelController.hide();
    _openMenu = null;
    _removePanelHistory();
    activeEscapeHandler = null;
    if (mounted) setState(() {});
  }

  /// The navigator popped the local history entry: the panel UI closes and
  /// the entry is already detached, so only the UI state is cleared here.
  void _handlePanelHistoryRemoved() {
    _panelHistory = null;
    _closeTimer?.cancel();
    _panelController.hide();
    _openMenu = null;
    activeEscapeHandler = null;
    if (mounted) setState(() {});
  }

  void _removePanelHistory() {
    final entry = _panelHistory;
    if (entry == null) return;
    _panelHistory = null;
    entry.remove();
  }

  @override
  void dispose() {
    _closeTimer?.cancel();
    _removePanelHistory();
    activeEscapeHandler = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final expanded = width >= Responsive.tabletMax;

    return CompositedTransformTarget(
      link: _anchorLink,
      child: OverlayPortal(
        controller: _panelController,
        overlayChildBuilder: (context) => CompositedTransformFollower(
          link: _anchorLink,
          showWhenUnlinked: false,
          offset: Offset(0, _headerHeight(context)),
          child: _openMenu == null
              ? const SizedBox.shrink()
              : _NavPanel(
                  menu: _openMenu!,
                  onEnter: () => _closeTimer?.cancel(),
                  onExit: _scheduleClose,
                  onClose: _closePanelNow,
                ),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: HomeThemeScope.of(context).surface,
            border: Border(
              bottom: BorderSide(
                color: HomeThemeScope.of(context).hairline,
                width: 1,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              expanded
                  ? _ExpandedHeader(
                      onMenu: widget.onMenu,
                      showSubNav: widget.showSubNav,
                      onMenuOpenPanel: _openPanel,
                      onMenuClosePanel: _scheduleClose,
                    )
                  : Container(
                      constraints: const BoxConstraints(minHeight: 58),
                      color: HomeThemeScope.of(context).surface,
                      padding: EdgeInsets.symmetric(
                        horizontal: Responsive.pageInset(context),
                      ),
                      child: _CompactHeader(onMenu: widget.onMenu),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  static double _headerHeight(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= Responsive.tabletMax ? 142 : 58;
}

// --------------------------------------------------------------- compact

class _CompactHeader extends StatelessWidget {
  const _CompactHeader({required this.onMenu});

  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    final store = context.watch<CommerceStore>();
    final user = context.watch<AuthProvider>().user;
    final erp = context.watch<ErpStore?>();
    final unread = store.unreadCount(user?.id ?? '');
    final path =
        GoRouter.maybeOf(context)?.routeInformationProvider.value.uri.path ??
        '/app';
    final isHomeRoot =
        path == '/app' ||
        path.startsWith('/kaarigar') ||
        path.startsWith('/owner');
    final canReturnToShop =
        !path.startsWith('/kaarigar') &&
        !path.startsWith('/owner') &&
        (user?.role == UserRole.kaarigar ||
            (user?.role == UserRole.owner &&
                (erp?.canAccess(isOwner: true, screen: 'storefront') ??
                    false)));
    final returnRoute = user?.role.homePath ?? '/owner';

    final compactWidth = MediaQuery.sizeOf(context).width;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 54,
          child: Row(
            children: [
              Transform.translate(
                offset: const Offset(-AppSpacing.screenH, 0),
                child: Semantics(
                  button: true,
                  label: 'Menu',
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      onPressed: onMenu,
                      tooltip: 'Menu',
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        Icons.menu,
                        size: 22,
                        color: HomeThemeScope.of(context).ink,
                      ),
                    ),
                  ),
                ),
              ),
              if (!isHomeRoot)
                IconButton(
                  onPressed: () => navBack(context),
                  tooltip: 'Back',
                  constraints: const BoxConstraints.tightFor(
                    width: 34,
                    height: 44,
                  ),
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.arrow_back_ios_new,
                    size: 18,
                    color: HomeThemeScope.of(context).ink,
                  ),
                ),
              Expanded(
                child: InkWell(
                  onTap: () => navGo(context, '/app'),
                  borderRadius: AppRadius.allSm,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        height: 28,
                        width: 28,
                        decoration: BoxDecoration(
                          color: HomeThemeScope.of(context).band,
                          border: Border.all(
                            color: HomeThemeScope.of(context).accent,
                          ),
                          borderRadius: AppRadius.allSm,
                        ),
                        child: Icon(
                          config.icon,
                          size: 15,
                          color: HomeThemeScope.of(context).accent,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            config.name.toUpperCase(),
                            maxLines: 1,
                            style: AppTypography.navLabel.copyWith(
                              color: HomeThemeScope.of(context).accent,
                              letterSpacing: 1.6,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (compactWidth >= 370)
                _HeaderIcon(
                  icon: Icons.favorite_border,
                  tooltip: 'Wishlist',
                  onTap: () => navTo(context, '/wishlist'),
                  count: store.wishlistCount,
                ),
              _AccountMenuButton(
                unread: unread,
                wishlistCount: store.wishlistCount,
                profileRoute: user == null ? '/login' : '/profile',
              ),
              if (canReturnToShop)
                IconButton(
                  tooltip: 'Back to main screen',
                  onPressed: () => navGo(context, returnRoute),
                  constraints: const BoxConstraints.tightFor(
                    width: 36,
                    height: 44,
                  ),
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.dashboard_outlined,
                    size: 20,
                    color: HomeThemeScope.of(context).accent,
                  ),
                ),
              _HeaderIcon(
                icon: Icons.shopping_bag_outlined,
                tooltip: 'Cart',
                onTap: () => showMiniCart(context),
                count: store.cartCount,
              ),
            ],
          ),
        ),
        if (path == '/app' || path == '/catalogue')
          Padding(
            padding: const EdgeInsets.only(bottom: 10, top: 2),
            child: Row(
              children: [
                Expanded(
                  child: Material(
                    color: HomeThemeScope.of(context).ground,
                    borderRadius: BorderRadius.circular(24),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () => showSearchOverlay(context),
                      child: Container(
                        height: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: HomeThemeScope.of(context).hairline,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Search "${config.name}" Collections',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: HomeThemeScope.of(context).inkMuted,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.search,
                              size: 18,
                              color: HomeThemeScope.of(context).ink,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: HomeThemeScope.of(context).band,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => navTo(context, '/custom-orders'),
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 11),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: HomeThemeScope.of(context).accentSoft,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.design_services_outlined,
                            size: 15,
                            color: HomeThemeScope.of(context).accent,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Custom',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: HomeThemeScope.of(context).accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One circular control standing in for the old notification / wishlist /
/// profile icons: tapping it opens a sheet with the three entries.
class _AccountMenuButton extends StatelessWidget {
  const _AccountMenuButton({
    required this.unread,
    required this.wishlistCount,
    required this.profileRoute,
  });

  final int unread;
  final int wishlistCount;
  final String profileRoute;

  void _openSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final maxHeight = MediaQuery.sizeOf(sheetContext).height * 0.85;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _sheetTile(
                    sheetContext,
                    context,
                    icon: Icons.receipt_long_outlined,
                    label: 'Orders & Payments',
                    destination: '/orders',
                  ),
                  _sheetTile(
                    sheetContext,
                    context,
                    icon: Icons.design_services_outlined,
                    label: 'Custom Orders',
                    destination: '/custom-orders',
                  ),
                  _sheetTile(
                    sheetContext,
                    context,
                    icon: Icons.location_on_outlined,
                    label: 'Addresses',
                    destination: '/addresses',
                  ),
                  _sheetTile(
                    sheetContext,
                    context,
                    icon: Icons.notifications_outlined,
                    label: 'Notifications',
                    badge: unread,
                    destination: '/notifications',
                  ),
                  _sheetTile(
                    sheetContext,
                    context,
                    icon: Icons.favorite_border,
                    label: 'Wishlist',
                    badge: wishlistCount,
                    destination: '/wishlist',
                  ),
                  _sheetTile(
                    sheetContext,
                    context,
                    icon: Icons.person_outline,
                    label: 'Account',
                    destination: profileRoute,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _sheetTile(
    BuildContext sheetContext,
    BuildContext headerContext, {
    required IconData icon,
    required String label,
    required String destination,
    int badge = 0,
  }) => ListTile(
    leading: Icon(icon, size: 22, color: AppPalette.ink),
    title: Text(label, style: AppTypography.body),
    trailing: badge > 0 ? _countPill(badge) : null,
    onTap: () {
      Navigator.pop(sheetContext);
      navTo(headerContext, destination);
    },
  );

  Widget _countPill(int count) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: const BoxDecoration(
      color: AppPalette.copper,
      borderRadius: BorderRadius.all(Radius.circular(10)),
    ),
    constraints: const BoxConstraints(minWidth: 18),
    child: Text(
      count > 99 ? '99+' : '$count',
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 10,
        fontWeight: FontWeight.w700,
        height: 1.3,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Account menu',
      child: Tooltip(
        message: 'Account menu',
        child: InkWell(
          onTap: () => _openSheet(context),
          customBorder: const CircleBorder(),
          child: SizedBox(
            height: 44,
            width: 44,
            child: Center(
              child: Container(
                height: 32,
                width: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppPalette.goldLight,
                  border: Border.all(color: AppPalette.gold),
                ),
                child: const Icon(
                  Icons.person_outline,
                  size: 18,
                  color: AppPalette.goldDark,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------------------- expanded

class _ExpandedHeader extends StatefulWidget {
  const _ExpandedHeader({
    required this.onMenu,
    required this.onMenuOpenPanel,
    required this.onMenuClosePanel,
    this.showSubNav = true,
  });

  final VoidCallback onMenu;
  final void Function(NavMenu menu) onMenuOpenPanel;
  final VoidCallback onMenuClosePanel;
  final bool showSubNav;

  @override
  State<_ExpandedHeader> createState() => _ExpandedHeaderState();
}

class _ExpandedHeaderState extends State<_ExpandedHeader> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _submitSearch() {
    final query = _searchController.text.trim();
    if (query.isNotEmpty) {
      navTo(context, '/catalogue?search=${Uri.encodeQueryComponent(query)}');
    } else {
      navTo(context, '/catalogue');
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    final store = context.watch<CommerceStore>();
    final user = context.watch<AuthProvider>().user;
    final erp = context.watch<ErpStore?>();
    final currentPath =
        GoRouter.maybeOf(context)?.routeInformationProvider.value.uri.path ??
        '/app';
    final isOnConsole =
        currentPath.startsWith('/kaarigar') ||
        currentPath.startsWith('/owner');
    final showSubNav =
        widget.showSubNav &&
        !currentPath.startsWith('/kaarigar') &&
        user?.role != UserRole.kaarigar;
    final canReturnToShop =
        !isOnConsole &&
        (user?.role == UserRole.kaarigar ||
            (user?.role == UserRole.owner &&
                (erp?.canAccess(isOwner: true, screen: 'storefront') ??
                    false)));
    final returnRoute = user?.role.homePath ?? '/owner';
    final showAnnouncement = !store.homeSectionHidden.contains('announcement');
    final announcement = store.homeSectionContentFor('announcement');
    final announcementItems = announcement?.customItems.isNotEmpty == true
        ? announcement!.customItems.map((e) => e.label).toList()
        : announcement?.title.trim().isNotEmpty == true
        ? announcement!.title
              .split(RegExp(r'\s*[|•—]+\s*'))
              .where((s) => s.trim().isNotEmpty)
              .toList()
        : const <String>[
            'Free Insured Shipping',
            'Easy Returns',
            'Lifetime Buyback',
          ];

    final goldRate = erp?.goldRates
        .where((r) => r.metal.toLowerCase().contains('gold') && r.ratePerGram > 0)
        .firstOrNull;
    final storeGold = store.goldRateInrPerGram;
    final rateLabel = goldRate != null
        ? 'GOLD RATE : ${goldRate.karat} ${config.currencySymbol}${goldRate.ratePerGram.toStringAsFixed(0)} / g'
        : storeGold != null && storeGold > 0
        ? 'GOLD RATE : 22KT ${config.currencySymbol}$storeGold / g'
        : '100% BIS HUID HALLMARKED';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // ----------------- TIER 0: LUXURY ANNOUNCEMENT RIBBON -----------------
        if (showAnnouncement)
          InkWell(
            onTap: announcement?.route.trim().isNotEmpty == true
                ? () => navTo(context, announcement!.route.trim())
                : null,
            child: Container(
              height: 28,
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color.lerp(
                      HomeThemeScope.of(context).accent,
                      HomeThemeScope.of(context).ink,
                      0.15,
                    )!,
                    HomeThemeScope.of(context).accent,
                    Color.lerp(
                      HomeThemeScope.of(context).accent,
                      HomeThemeScope.of(context).ink,
                      0.15,
                    )!,
                  ],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
              ),
              alignment: Alignment.center,
              padding: EdgeInsets.symmetric(
                horizontal: Responsive.pageInset(context),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < announcementItems.length; i++) ...[
                      if (i > 0)
                        Container(
                          width: 28,
                          height: 0.8,
                          margin: const EdgeInsets.symmetric(horizontal: 14),
                          color: Colors.white.withValues(alpha: 0.6),
                        ),
                      Text(
                        announcementItems[i],
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

        // ----------------- TIER 1: AIRY WHITE LUXURY BRAND HEADER -----------------
        Container(
          constraints: const BoxConstraints(minHeight: 64),
          color: HomeThemeScope.of(context).surface,
          padding: EdgeInsets.symmetric(
            horizontal: Responsive.pageInset(context),
            vertical: 8,
          ),
          child: Row(
            children: [
              // 1. Left: Live Gold Rate Badge
              Flexible(
                flex: 3,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: InkWell(
                    onTap: () => navTo(
                      context,
                      '/catalogue?category=${Uri.encodeQueryComponent('Gold Coins & Bars')}',
                    ),
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  HomeThemeScope.of(context).accentSoft,
                                  HomeThemeScope.of(context).accent,
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: Icon(
                              Icons.toll,
                              size: 12,
                              color: HomeThemeScope.of(context).surface,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              rateLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: HomeThemeScope.of(context).ink,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 2. Center: Symmetrical Heritage Wordmark
              Expanded(
                flex: 5,
                child: Center(
                  child: InkWell(
                    onTap: () => navGo(context, '/app'),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 2,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Transform.rotate(
                                  angle: 0.785398,
                                  child: Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: HomeThemeScope.of(context).accent,
                                        width: 1.4,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Text(
                                  config.name.toUpperCase(),
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: HomeThemeScope.of(context).accent,
                                    fontSize: 19,
                                    fontFamily: HomeThemeScope.of(context).displayFont,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 2.4,
                                    height: 1.1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            config.tagline.isNotEmpty
                                ? config.tagline
                                : 'Visibly Brilliant · Fine Jewellery Atelier',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: HomeThemeScope.of(context).inkMuted,
                              fontSize: 10.5,
                              fontStyle: FontStyle.italic,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 3. Right: Pill Search + Profile + Orders + Shopping Bag
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: MediaQuery.sizeOf(context).width >= 1320 ? 205 : 165,
                    height: 36,
                    decoration: BoxDecoration(
                      color: HomeThemeScope.of(context).band,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: HomeThemeScope.of(context).hairline,
                      ),
                    ),
                    padding: const EdgeInsets.only(left: 14, right: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (_) => _submitSearch(),
                            style: TextStyle(
                              fontSize: 12.5,
                              color: HomeThemeScope.of(context).ink,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Click to Search...',
                              hintStyle: TextStyle(
                                fontSize: 12,
                                color: HomeThemeScope.of(context).inkMuted,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Search',
                          onPressed: _submitSearch,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 28,
                            height: 28,
                          ),
                          icon: Icon(
                            Icons.search,
                            size: 18,
                            color: HomeThemeScope.of(context).ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: user?.name.isNotEmpty == true
                        ? '${user!.name} · My Details'
                        : 'Profile & My Details',
                    child: InkWell(
                      onTap: () => _showProfileDetailsModal(context, user),
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.person_outline,
                              size: 21,
                              color: HomeThemeScope.of(context).ink,
                            ),
                            if (user?.name.isNotEmpty == true) ...[
                              const SizedBox(width: 4),
                              Text(
                                user!.name.split(' ').first,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: HomeThemeScope.of(context).ink,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  Tooltip(
                    message: 'Returns & Orders',
                    child: IconButton(
                      onPressed: () => navTo(context, '/orders'),
                      icon: Icon(
                        Icons.receipt_long_outlined,
                        size: 20,
                        color: HomeThemeScope.of(context).ink,
                      ),
                    ),
                  ),
                  Tooltip(
                    message: 'Shopping Bag',
                    child: InkWell(
                      onTap: () => showMiniCart(context),
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 6,
                        ),
                        child: Badge(
                          isLabelVisible: store.cartCount > 0,
                          label: Text(
                            '${store.cartCount}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          backgroundColor: HomeThemeScope.of(context).accent,
                          child: Icon(
                            Icons.shopping_bag_outlined,
                            size: 21,
                            color: HomeThemeScope.of(context).ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // ----------------- TIER 2: AIRY SUB-NAVIGATION STRIP (48px) -----------------
        if (showSubNav)
          Container(
          height: 48,
          decoration: BoxDecoration(
            color: HomeThemeScope.of(context).surface,
            border: Border(
              top: BorderSide(color: HomeThemeScope.of(context).hairline),
            ),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: Responsive.pageInset(context),
          ),
          child: Row(
            children: [
              // Menu drawer trigger ("All")
              InkWell(
                onTap: widget.onMenu,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.menu,
                        size: 17,
                        color: HomeThemeScope.of(context).ink,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'All',
                        style: TextStyle(
                          color: HomeThemeScope.of(context).ink,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              if (currentPath != '/app' && !isOnConsole) ...[
                const SizedBox(width: 6),
                InkWell(
                  onTap: () => navBack(context),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: HomeThemeScope.of(context).band,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: HomeThemeScope.of(context).accentSoft,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.arrow_back_ios_new,
                          size: 12,
                          color: HomeThemeScope.of(context).accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Back',
                          style: TextStyle(
                            color: HomeThemeScope.of(context).accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(width: 10),

              // Airy centered / scrollable tabs with delicate outline icons
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _subNavLink(
                          context,
                          'Home',
                          '/app',
                          icon: Icons.home_outlined,
                        ),
                        _subNavLink(
                          context,
                          'Jewellery Catalogue',
                          '/catalogue',
                          icon: Icons.diamond_outlined,
                        ),
                        _subNavLink(
                          context,
                          'Custom Orders',
                          '/custom-orders',
                          icon: Icons.design_services_outlined,
                        ),
                        _subNavLink(
                          context,
                          'Orders & Payments',
                          '/orders',
                          icon: Icons.local_shipping_outlined,
                        ),
                        _subNavLink(
                          context,
                          'Coupons',
                          '/coupons',
                          icon: Icons.card_giftcard_outlined,
                        ),
                        _subNavLink(
                          context,
                          'Customer Service',
                          '/faq',
                          icon: Icons.support_agent_outlined,
                        ),
                        Container(
                          width: 1,
                          height: 16,
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                          color: HomeThemeScope.of(context).hairline,
                        ),
                        for (final col in store.visibleCollections.take(4))
                          _subNavLink(
                            context,
                            col.name,
                            col.route,
                            icon: Icons.auto_awesome_outlined,
                          ),
                        if (store.visibleCollections.isEmpty)
                          for (final cat in store.liveCategoryNames.take(3))
                            _subNavLink(
                              context,
                              cat,
                              '/catalogue?category=${Uri.encodeQueryComponent(cat)}',
                            ),
                        _subNavLink(
                          context,
                          'Bestsellers',
                          '/catalogue?sort=Best%20sellers',
                        ),
                        _subNavLink(
                          context,
                          "Today's Deals",
                          '/catalogue?sort=Discount',
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              if (canReturnToShop) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => navGo(context, returnRoute),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: HomeThemeScope.of(context).band,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: HomeThemeScope.of(context).accentSoft,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.arrow_back,
                          size: 14,
                          color: HomeThemeScope.of(context).accent,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Back to main screen',
                          style: TextStyle(
                            color: HomeThemeScope.of(context).accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _subNavLink(
    BuildContext context,
    String label,
    String route, {
    IconData? icon,
  }) {
    final currentUri = GoRouter.maybeOf(context)?.routeInformationProvider.value.uri;
    final currentFull = currentUri?.toString() ?? '';
    final currentPath = currentUri?.path ?? '';
    final routeUri = Uri.parse(route);
    final isActive = routeUri.queryParameters.isNotEmpty
        ? currentFull == route
        : currentPath == routeUri.path;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: InkWell(
        onTap: () => navTo(context, route),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isActive
                    ? HomeThemeScope.of(context).accent
                    : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 15,
                  color: isActive
                      ? HomeThemeScope.of(context).accent
                      : HomeThemeScope.of(context).inkMuted,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  color: isActive
                      ? HomeThemeScope.of(context).accent
                      : HomeThemeScope.of(context).ink,
                  fontSize: 12,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  letterSpacing: 0.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.menu,
    required this.onEnter,
    required this.onExit,
  });

  final NavMenu menu;
  final VoidCallback onEnter;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => onEnter(),
      onExit: (_) => onExit(),
      child: InkWell(
        onTap: () {
          onExit();
          navTo(context, menu.route);
        },
        borderRadius: AppRadius.allXs,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 7,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                menu.label.toUpperCase(),
                style: AppTypography.navLabel.copyWith(
                  fontSize: 12,
                  letterSpacing: 0.6,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------- hover panel

class _NavPanel extends StatefulWidget {
  const _NavPanel({
    required this.menu,
    required this.onEnter,
    required this.onExit,
    required this.onClose,
  });

  final NavMenu menu;
  final VoidCallback onEnter;
  final VoidCallback onExit;
  final VoidCallback onClose;

  @override
  State<_NavPanel> createState() => _NavPanelState();
}

class _NavPanelState extends State<_NavPanel> {
  int _selectedCategory = 0;

  NavMenu get menu => widget.menu;
  VoidCallback get onClose => widget.onClose;

  void _follow(BuildContext context, String route) {
    onClose();
    navTo(context, route);
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => widget.onEnter(),
      onExit: (_) => widget.onExit(),
      child: Container(
        key: const Key('nav-panel'),
        color: Colors.transparent,
        padding: const EdgeInsets.only(top: 2),
        child: Container(
          constraints: const BoxConstraints(maxHeight: 520),
          decoration: const BoxDecoration(
            color: AppPalette.surface,
            border: Border(bottom: BorderSide(color: AppPalette.hairline)),
            boxShadow: AppShadows.lift,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: Responsive.pageInset(context),
            vertical: AppSpacing.xxl,
          ),
          child: SingleChildScrollView(child: _panelBody(context)),
        ),
      ),
    );
  }

  Widget _panelBody(BuildContext context) {
    if (menu.categories.isNotEmpty) return _categoriesPanel(context);
    if (menu.groups.isNotEmpty) return _groupsPanel(context);
    return _tilesPanel(context);
  }

  Widget _link(BuildContext context, NavFacet facet, {double thumb = 44}) {
    return InkWell(
      onTap: () => _follow(context, facet.route),
      borderRadius: AppRadius.allSm,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: thumb,
              width: thumb,
              decoration: BoxDecoration(
                color: AppPalette.warm,
                borderRadius: AppRadius.allXs,
                border: Border.all(color: AppPalette.hairline),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.diamond_outlined,
                size: 18,
                color: AppPalette.copper,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              facet.label,
              style: AppTypography.caption.copyWith(
                color: AppPalette.ink,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Metals: left category column (hover switches) + right facet groups (Â§5.3).
  Widget _categoriesPanel(BuildContext context) {
    final selected =
        menu.categories[_selectedCategory < menu.categories.length
            ? _selectedCategory
            : 0];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < menu.categories.length; i++)
                MouseRegion(
                  onEnter: (_) => setState(() => _selectedCategory = i),
                  child: InkWell(
                    onTap: () => _follow(context, menu.categories[i].route),
                    borderRadius: AppRadius.allXs,
                    child: Container(
                      color: i == _selectedCategory
                          ? AppPalette.copperTint.withValues(alpha: 0.5)
                          : Colors.transparent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.sm,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              menu.categories[i].label,
                              style: AppTypography.caption.copyWith(
                                color: AppPalette.ink,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Container(width: 1, color: AppPalette.hairline),
        const SizedBox(width: AppSpacing.xl),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => _follow(context, selected.route),
                child: Text(
                  selected.label,
                  style: AppTypography.sectionTitle.copyWith(fontSize: 16),
                ),
              ),
              const SizedBox(height: 2),
              InkWell(
                onTap: () => _follow(context, selected.route),
                child: Text(
                  'All ${menu.label} ${selected.label}',
                  style: AppTypography.caption.copyWith(
                    color: AppPalette.copperDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (selected.groups.isEmpty)
                Text(
                  'New designs are being added to this category.',
                  style: AppTypography.caption.copyWith(
                    color: AppPalette.textMuted,
                  ),
                ),
              for (final group in selected.groups) ...[
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    group.title.toUpperCase(),
                    style: AppTypography.eyebrow.copyWith(fontSize: 11),
                  ),
                ),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final facet in group.links) _link(context, facet),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Gifts: headed groups (Â§4.2).
  Widget _groupsPanel(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.xxxl,
      runSpacing: AppSpacing.xl,
      crossAxisAlignment: WrapCrossAlignment.start,
      children: [
        for (final group in menu.groups)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                group.title.toUpperCase(),
                style: AppTypography.eyebrow.copyWith(fontSize: 11),
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final facet in group.links) _link(context, facet),
            ],
          ),
      ],
    );
  }

  /// Collections / Virtual / By Price / Solitaire: single tile grid (Â§4.2).
  Widget _tilesPanel(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.md,
      children: [
        for (final tile in menu.tiles)
          InkWell(
            onTap: () => _follow(context, tile.route),
            borderRadius: AppRadius.allSm,
            child: Container(
              width: 150,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.md,
              ),
              decoration: BoxDecoration(
                color: AppPalette.warm,
                borderRadius: AppRadius.allSm,
                border: Border.all(color: AppPalette.hairline),
              ),
              child: Text(
                tile.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(
                  color: AppPalette.ink,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ----------------------------------------------------------------- shared

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.count = 0,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            height: 44,
            width: 44,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Icon(icon, size: 22, color: AppPalette.ink),
                if (count > 0)
                  Positioned(
                    right: 2,
                    top: 2,
                    child: Semantics(
                      container: true,
                      liveRegion: true,
                      label: '$tooltip, $count items',
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: const BoxDecoration(
                          color: AppPalette.copper,
                          borderRadius: BorderRadius.all(Radius.circular(8)),
                        ),
                        constraints: const BoxConstraints(minWidth: 15),
                        child: Text(
                          count > 99 ? '99+' : '$count',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _showProfileDetailsModal(BuildContext context, AppUser? user) {
  final tokens = HomeThemeScope.of(context);
  showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final displayName = user?.name.isNotEmpty == true
          ? user!.name
          : 'Jewellery Buyer';
      final email = user?.displayEmail ?? 'Not provided';
      final phone = user?.phone.isNotEmpty == true
          ? user!.phone
          : 'Not provided';
      final role = user?.role.label ?? 'Verified B2B Retailer';
      final String gstin = user?.gstin?.isNotEmpty == true
          ? '${user!.gstin} (Active)'
          : 'Not provided';
      final String deliveryHub = user?.deliveryHub?.isNotEmpty == true
          ? user!.deliveryHub!
          : 'Not provided';

      return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: tokens.surface,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Header with initials and close button
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: tokens.ink,
                      foregroundColor: tokens.accentSoft,
                      child: Text(
                        user?.initials ?? 'CF',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: tokens.ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.band,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: tokens.accent,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.verified,
                                  size: 12,
                                  color: AppPalette.success,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  role,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: tokens.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.close,
                        size: 20,
                        color: tokens.inkMuted,
                      ),
                      onPressed: () => Navigator.pop(dialogContext),
                    ),
                  ],
                ),

                const SizedBox(height: 18),
                Divider(height: 1, color: tokens.hairline),
                const SizedBox(height: 14),

                // Details Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: tokens.ground,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: tokens.hairline),
                  ),
                  child: Column(
                    children: [
                      _profileInfoRow(Icons.phone_outlined, 'Phone', phone, tokens: tokens),
                      const SizedBox(height: 10),
                      _profileInfoRow(Icons.email_outlined, 'Email', email, tokens: tokens),
                      const SizedBox(height: 10),
                      _profileInfoRow(
                        Icons.badge_outlined,
                        'Trade GSTIN',
                        gstin,
                        tokens: tokens,
                      ),
                      const SizedBox(height: 10),
                      _profileInfoRow(
                        Icons.location_on_outlined,
                        'Delivery Hub',
                        deliveryHub,
                        tokens: tokens,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Quick Navigation Tiles
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.receipt_long_outlined,
                    color: tokens.accent,
                  ),
                  title: const Text(
                    'Your Orders & Invoices',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  onTap: () {
                    Navigator.pop(dialogContext);
                    navTo(context, '/orders');
                  },
                ),
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.design_services_outlined,
                    color: tokens.accent,
                  ),
                  title: const Text(
                    'Custom Design Orders',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  onTap: () {
                    Navigator.pop(dialogContext);
                    navTo(context, '/custom-orders');
                  },
                ),
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.location_on_outlined,
                    color: tokens.accent,
                  ),
                  title: const Text(
                    'Manage Delivery Addresses',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  onTap: () {
                    Navigator.pop(dialogContext);
                    navTo(context, '/addresses');
                  },
                ),
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.manage_accounts_outlined,
                    color: tokens.accent,
                  ),
                  title: const Text(
                    'Complete Account Hub & Settings',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  onTap: () {
                    Navigator.pop(dialogContext);
                    navTo(context, '/profile');
                  },
                ),

                const SizedBox(height: 8),

                // Full Profile Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: tokens.accent,
                      foregroundColor: tokens.surface,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      navTo(context, '/profile');
                    },
                    child: const Text(
                      'View Full Account Profile',
                      style: TextStyle(fontWeight: FontWeight.bold),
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

Widget _profileInfoRow(
  IconData icon,
  String label,
  String value, {
  required ResolvedHomeTokens tokens,
}) {
  return Row(
    children: [
      Icon(icon, size: 16, color: tokens.inkMuted),
      const SizedBox(width: 8),
      Text(
        '$label: ',
        style: TextStyle(
          fontSize: 12,
          color: tokens.inkMuted,
          fontWeight: FontWeight.w500,
        ),
      ),
      Expanded(
        child: Text(
          value,
          textAlign: TextAlign.end,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: tokens.ink,
          ),
        ),
      ),
    ],
  );
}
