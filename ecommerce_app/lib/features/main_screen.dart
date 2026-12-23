import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:common_widgets/common_widgets.dart';
import 'package:provider/provider.dart';
import '../core/business_config.dart';
import '../core/models/coupon.dart';
import '../core/models/user.dart';
import '../core/navigation/nav_helpers.dart';
import '../core/pricing.dart';
import '../core/store/commerce_store.dart';
import '../core/store/erp_store.dart';
import 'auth/providers/auth_provider.dart';
import 'catalogue/screens/catalogue_screen.dart';
import 'config/providers/business_config_provider.dart';
import 'home/home_layout.dart';
import 'home/home_sections.dart';
import 'home/home_skeleton.dart';
import 'home/home_tokens.dart';
import '../widgets/search_action_buttons.dart';
import 'profile/screens/profile_screen.dart';
import 'shell/bottom_bar.dart';
import 'shell/site_footer.dart';
import 'shell/store_shell.dart';

/// Customer shell: top USP strip · responsive header · body · bottom bar
/// (compact only) · cookie banner (architecture §5).
///
/// The bottom bar carries the four verified destinations — Home, Catalogue
/// (listing with its grid/list view toggle), Cart(n), Account — and the
/// drawer opens from the header's menu button.
class MainScreen extends StatefulWidget {
  /// Home section order (§6.1). Pass a customised [HomeLayout] to reorder
  /// sections without touching the shell.
  final HomeLayout? layout;

  const MainScreen({super.key, this.layout});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  /// The bar's own visual indices: 0 Home · 1 Catalogue · 3 Account.
  /// Slot 2 is Cart, which pushes its own route and never rests here.
  int _currentIndex = 0;

  bool get _showBottomBar => MediaQuery.sizeOf(context).width < 768;

  @override
  Widget build(BuildContext context) {
    return _HomeTab(layout: widget.layout);
  }
}

// ----------------------------------------------------------------- home tab

class _HomeTab extends StatefulWidget {
  const _HomeTab({this.layout});

  final HomeLayout? layout;

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab>
    with SingleTickerProviderStateMixin {
  final _searchController = TextEditingController();

  /// Skeleton holds the screen for §6.3's minimum ~300 ms before the real
  /// sections paint, so first load never flickers.
  late final AnimationController _loaded = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  bool _showContent = false;

  @override
  void initState() {
    super.initState();
    _loaded.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted && !_showContent) {
        setState(() => _showContent = true);
      }
    });
    _loaded.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        Provider.of<CommerceStore>(
          context,
          listen: false,
        ).fetchLiveCatalog();
      } on ProviderNotFoundException {
        // Lightweight unit tests may mount MainScreen without CommerceStore.
      }
    });
  }

  @override
  void dispose() {
    _loaded.dispose();
    _searchController.dispose();
    super.dispose();
  }

  static bool _isHomeSectionEmpty({
    required String id,
    required CommerceStore store,
    required BusinessConfig? config,
    required bool isMobile,
  }) {
    final content = store.homeSectionContentFor(id);
    if (content != null) {
      if (!content.isVisibleForDevice(isMobile: isMobile)) return true;
      if (content.templateId.isNotEmpty) {
        if (content.hideWhenEmpty &&
            (content.templateId == 'product_rail' ||
                content.templateId == 'product_grid') &&
            store.homeProductsFor(id).isEmpty) {
          return true;
        }
        return false;
      }
      if (content.displayMode == 'products') {
        return content.hideWhenEmpty && store.homeProductsFor(id).isEmpty;
      }
      if (content.displayMode == 'banner' ||
          content.displayMode == 'promotion') {
        return false;
      }
      if (content.cardStyle == 'box_collage' && content.customItems.isNotEmpty) {
        return false;
      }
    }

    final showPrices = config?.rules.showPrices ?? true;
    final isJewellery = (config?.type ?? BusinessType.jewellery) == BusinessType.jewellery;
    final customSlotsEmpty = content?.customItems.isEmpty ?? true;

    switch (id) {
      case 'hero':
        final hasSlides = (store.heroSlides ?? const []).any((s) => s.enabled);
        final hasCoupons = store.coupons.any((c) => c.isLive && !c.isExhausted);
        return !hasSlides && !hasCoupons;
      case 'express':
        final hasHeadline = content?.sectionName.trim().isNotEmpty ?? false;
        final hasSubhead = content?.title.trim().isNotEmpty ?? false;
        final hasBody = content?.body.trim().isNotEmpty ?? false;
        return !hasHeadline && !hasSubhead && !hasBody && !store.seedDemoData;
      case 'recentlyViewed':
        return store.recentlyViewed.isEmpty;
      case 'bestsellers':
        return store.homeProductsFor('bestsellers').isEmpty;
      case 'trending':
        return store.homeProductsFor('trending').isEmpty;
      case 'deals':
        return !showPrices ||
            store
                .homeProductsFor('deals')
                .where((p) => p.isAvailable && p.hasDiscount)
                .isEmpty;
      case 'details':
        return store.homeProductsFor('details').isEmpty;
      case 'completeLook':
        return CompleteLookRail.looksFor(
          store.homeProductsFor('completeLook'),
        ).isEmpty;
      case 'newArrivals':
        final hasExplicitIds = content?.productIds.isNotEmpty ?? false;
        return customSlotsEmpty &&
            store.homeProductsFor('newArrivals').isEmpty &&
            (hasExplicitIds || store.shopProducts.isEmpty);
      case 'collections':
        return store.visibleCollections.isEmpty && customSlotsEmpty;
      case 'categories':
        if (!customSlotsEmpty) return false;
        if (store.seedDemoData) {
          return config?.categories.isEmpty ?? false;
        }
        final activeCatKeys = store.shopProducts
            .map((p) => p.category.trim().toLowerCase())
            .where((k) => k.isNotEmpty)
            .toSet();
        return store.liveCategoryNames
            .where((c) => activeCatKeys.contains(c.trim().toLowerCase()))
            .isEmpty;
      case 'metal':
        if (!isJewellery) return true;
        if (!customSlotsEmpty || store.homeProductsFor('metal').isNotEmpty) {
          return false;
        }
        return !ShopByMetal.hasAvailableMetal(store.shopProducts);
      case 'price':
        return !showPrices;
      case 'bridal':
      case 'occasion':
      case 'gifts':
      case 'services':
      case 'about':
        return !isJewellery;
      default:
        return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = _watchOptional<CommerceStore>(context);
    final config = _watchOptional<BusinessConfigProvider>(context)?.config;
    final resolvedTokens = ResolvedHomeTokens.resolve(store?.homeTokens);
    return HomeThemeScope(
      tokens: resolvedTokens,
      child: CustomScrollView(
      cacheExtent: 320,
      slivers: [
        Selector<CommerceStore, String>(
          selector: (_, store) {
            final enabledSlides = (store.heroSlides ?? const [])
                .where((s) => s.enabled)
                .length;
            final liveCoupons = store.coupons
                .where((c) => c.isLive && !c.isExhausted)
                .length;
            final layoutKey = store.hasHomeEdits
                ? '${store.homeSectionOrder.join(',')}|${store.homeSectionHidden.join(',')}|${store.homeSectionContentRevision}'
                : 'standard';
            return '$layoutKey|$enabledSlides|$liveCoupons|${store.recentlyViewed.length}|${store.seedDemoData}|${store.shopProducts.length}|${store.visibleCollections.length}|${store.liveCategoryNames.length}|${config?.type.name ?? ''}|${config?.rules.showPrices ?? true}';
          },
          builder: (context, _, _) {
            final store = context.read<CommerceStore>();
            final layout = widget.layout ?? resolveHomeLayout(store);
            final footerSection = layout.sections
                .where((section) => section.id == 'footer')
                .firstOrNull;
            final sections = layout.sections
                .where((section) => section.id != 'footer')
                .toList();
            final showFooter =
                !store.hasHomeEdits ||
                !store.homeSectionHidden.contains('footer');
            final isMobile = Responsive.isMobile(context);

            // Compute top gaps skipping EVERY section known to render empty
            // (including empty stock-backed rails like bestsellers) so empty
            // slots never inject `sectionGap` or `groupGap` above the first
            // or next visible section.
            final sectionTopGaps = List<double>.filled(sections.length, 0);
            String? prevActiveId;
            for (var i = 0; i < sections.length; i++) {
              final id = sections[i].id;
              if (_isHomeSectionEmpty(
                id: id,
                store: store,
                config: config,
                isMobile: isMobile,
              )) {
                sectionTopGaps[i] = 0;
                continue;
              }
              sectionTopGaps[i] = prevActiveId == null
                  ? 0
                  : resolvedTokens.gapBetween(
                      prevActiveId,
                      id,
                      isMobile: isMobile,
                    );
              prevActiveId = id;
            }

            final contentItemCount = _showContent
                ? sections.length + 1 + (showFooter ? 1 : 0)
                : 1;

            return SliverPadding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
              sliver: SliverList.builder(
                itemCount: contentItemCount,
                itemBuilder: (context, index) {
                  if (!_showContent) {
                    return const HomeSkeleton(key: Key('home-skeleton'));
                  }
                  if (index < sections.length) {
                    final section = sections[index];
                    return _CollapsibleSectionSpacing(
                      topGap: sectionTopGaps[index],
                      child: RepaintBoundary(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            KeyedSubtree(
                              key: Key('home-section-${section.id}'),
                              child: Builder(
                                builder: (sectionContext) =>
                                    section.build(sectionContext),
                              ),
                            ),
                            if (section.id == 'hero')
                              Selector<CommerceStore, String>(
                                selector: (_, store) => store.coupons
                                    .map(
                                      (c) =>
                                          '${c.code}:${c.flatOffInr}:${c.minSubtotal}:'
                                          '${c.isLive}:${c.isExhausted}',
                                    )
                                    .join('|'),
                                builder: (context, _, _) => _HomeOffersStrip(
                                  coupons:
                                      context.read<CommerceStore>().coupons,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  }
                  if (index == sections.length) {
                    return Padding(
                      padding: const EdgeInsets.only(
                        top: AppSpacing.xl,
                        bottom: AppSpacing.xxl,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (store.shopProducts.isNotEmpty) ...[
                            Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.screenH,
                              ),
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: AppPalette.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppPalette.border),
                              ),
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 16,
                                runSpacing: 12,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'CURATED ATELIER VAULT',
                                        style: AppTypography.eyebrow.copyWith(
                                          color: AppPalette.goldDark,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Explore All ${store.shopProducts.length} BIS Hallmarked Creations',
                                        style: AppTypography.title.copyWith(
                                          fontSize: 18,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Filter by metal, purity, weight, gemstone or price band.',
                                        style: AppTypography.caption.copyWith(
                                          color: AppPalette.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  FilledButton.icon(
                                    onPressed: () =>
                                        navTo(context, '/catalogue'),
                                    icon: const Icon(
                                      Icons.grid_view_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('Browse Full Catalogue'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xl),
                          ],
                          RepaintBoundary(
                            child: Builder(builder: _buildEnterpriseTrustMatrix),
                          ),
                        ],
                      ),
                    );
                  }
                  if (footerSection != null) {
                    return KeyedSubtree(
                      key: const Key('home-section-footer'),
                      child: RepaintBoundary(
                        child: Builder(
                          builder: (context) => footerSection.build(context),
                        ),
                      ),
                    );
                  }
                  return const RepaintBoundary(child: SiteFooter());
                },
              ),
            );
          },
        ),
      ],
    ),
    );
  }

  static T? _watchOptional<T>(BuildContext context) {
    try {
      return Provider.of<T>(context);
    } on ProviderNotFoundException {
      return null;
    }
  }

  Widget _buildCustomerCommandBar(BuildContext context) {
    final auth = _watchOptional<AuthProvider>(context);
    final commerce = _watchOptional<CommerceStore>(context);
    final erp = _watchOptional<ErpStore>(context);
    final user = auth?.user;

    final goldRate =
        erp?.goldRates
            .where(
              (r) =>
                  r.metal.toLowerCase().contains('gold') && r.ratePerGram > 0,
            )
            .firstOrNull ??
        null;
    final storeGold = commerce?.goldRateInrPerGram;
    final storeSilver = commerce?.silverRateInrPerGram;
    final rateParts = <String>[
      if (goldRate != null)
        '${goldRate.metal} ${goldRate.karat}: ₹${goldRate.ratePerGram.toStringAsFixed(0)}/g'
      else if (storeGold != null)
        'Gold: ${Pricing.money(storeGold)}/g',
      if (storeSilver != null) 'Silver: ${Pricing.money(storeSilver)}/g',
    ];

    final customerOrders = user == null || commerce == null
        ? const []
        : commerce.ordersForCustomer(user.id);
    final erpOrders = erp?.customerOrders ?? const [];
    final totalOrdersCount = customerOrders.length + erpOrders.length;
    final activeTrackCount =
        customerOrders.where((o) => o.status.isActive).length +
        erpOrders
            .where(
              (o) =>
                  o.deliveryStatus != 'delivered' &&
                  o.status != 'cancelled' &&
                  o.status != 'returned',
            )
            .length;
    final pendingDue = erpOrders
        .where((o) => o.status != 'cancelled' && o.status != 'returned')
        .fold<double>(0, (sum, o) => sum + o.balanceDue);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenH,
        vertical: 10,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF1A1614), Color(0xFF0D5C58)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFF4ADE80),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  rateParts.isNotEmpty
                      ? 'LIVE BULLION: ${rateParts.join('  •  ')}'
                      : 'FREE INSURED SHIPPING  •  EASY RETURNS  •  LIFETIME BUYBACK  •  100% BIS HUID',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFF6E7C8),
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
          if (user != null && user.role == UserRole.customer)
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _commandPill(
                  icon: Icons.local_shipping_outlined,
                  label: activeTrackCount > 0
                      ? 'Track Active ($activeTrackCount)'
                      : 'Orders ($totalOrdersCount)',
                  highlight: activeTrackCount > 0,
                  onTap: () => navTo(context, '/orders'),
                ),
                _commandPill(
                  icon: Icons.payments_outlined,
                  label: pendingDue > 0
                      ? 'Due: ₹${pendingDue.toStringAsFixed(0)}'
                      : 'Payments Settled',
                  highlight: pendingDue > 0,
                  onTap: () => navTo(context, '/orders?tab=payments'),
                ),
              ],
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _commandPill(
                  icon: Icons.auto_awesome_outlined,
                  label: 'Explore Collections',
                  highlight: false,
                  onTap: () => navTo(context, '/catalogue'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _commandPill({
    required IconData icon,
    required String label,
    required bool highlight,
    required VoidCallback onTap,
  }) {
    return Material(
      color: highlight
          ? const Color(0xFFD4AF37).withValues(alpha: 0.22)
          : Colors.white.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: highlight
                  ? const Color(0xFFD4AF37).withValues(alpha: 0.7)
                  : Colors.white.withValues(alpha: 0.2),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13.5, color: const Color(0xFFF6E7C8)),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFF6E7C8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMarketplaceTopStrip(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenH,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF0D5C58), // High-density marketplace navy
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 6,
        children: [
          // Location / Pincode Selector
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 16,
                color: Color(0xFF1B7D78),
              ),
              const SizedBox(width: 6),
              RichText(
                text: const TextSpan(
                  style: TextStyle(fontSize: 12, color: Colors.white),
                  children: [
                    TextSpan(
                      text: 'Deliver to ',
                      style: TextStyle(color: Color(0xFFCCCCCC)),
                    ),
                    TextSpan(
                      text: 'Hyderabad 500082',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    TextSpan(
                      text: ' • Express 24-hr Dispatch',
                      style: TextStyle(color: Color(0xFF00A8E8), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Live Gold Rate Pulse Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.5),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFF00FF66),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'LIVE MCX BULLION: 24K: ₹7,650/g  |  22K: ₹7,010/g  |  Silver: ₹92/g',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFF7E7CE),
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ),

          // Enterprise B2B Trust Markers
          Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(
                Icons.verified_user_outlined,
                size: 14,
                color: Color(0xFF00FF66),
              ),
              SizedBox(width: 4),
              Text(
                '100% BIS Hallmarked (HUID) • Net Wt Billing Guarantee',
                style: TextStyle(
                  fontSize: 11,
                  color: Color(0xFFE0E0E0),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEnterpriseSearchBar(BuildContext context, dynamic config) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          // Category prefix
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              borderRadius: BorderRadius.horizontal(left: Radius.circular(7)),
              border: Border(right: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'All Categories',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF334155),
                  ),
                ),
                SizedBox(width: 4),
                Icon(Icons.arrow_drop_down, size: 18, color: Color(0xFF64748B)),
              ],
            ),
          ),
          // Search Input
          Expanded(
            child: TextField(
              controller: _searchController,
              style: const TextStyle(fontSize: 14),
              decoration: const InputDecoration(
                hintText:
                    'Search 22K Gold Rings, Solitaire Necklaces, Temple Bangles, Gold Coins...',
                hintStyle: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 14),
              ),
              onSubmitted: (value) {
                final search = value.trim();
                if (search.isNotEmpty) {
                  navTo(
                    context,
                    '/catalogue?search=${Uri.encodeQueryComponent(search)}',
                  );
                }
              },
            ),
          ),
          // Search Action Button
          Material(
            color: const Color(0xFF1B7D78),
            borderRadius: const BorderRadius.horizontal(
              right: Radius.circular(7),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                final search = _searchController.text.trim();
                if (search.isNotEmpty) {
                  navTo(
                    context,
                    '/catalogue?search=${Uri.encodeQueryComponent(search)}',
                  );
                }
              },
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Icon(Icons.search, size: 20, color: Color(0xFF111827)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMarketplaceCategoryRibbon(
    BuildContext context,
    dynamic config,
    CommerceStore store,
  ) {
    if (!store.seedDemoData && store.dynamicCategories.isEmpty) {
      return const SizedBox.shrink();
    }
    final categories = store.dynamicCategories.isNotEmpty
        ? store.dynamicCategories
              .map(
                (c) => {
                  'name': c.name,
                  'icon': c.iconEmoji ?? '✨',
                  'route':
                      '/catalogue?category=${Uri.encodeQueryComponent(c.name)}',
                },
              )
              .toList()
        : [
            {
              'name': 'Rings',
              'icon': '💍',
              'route': '/catalogue?category=Rings',
            },
            {
              'name': 'Necklaces',
              'icon': '📿',
              'route': '/catalogue?category=Necklaces',
            },
            {
              'name': 'Bangles',
              'icon': '👑',
              'route': '/catalogue?category=Bangles%20%26%20Bracelets',
            },
            {
              'name': 'Earrings',
              'icon': '✨',
              'route': '/catalogue?category=Earrings',
            },
            {
              'name': 'Pendants',
              'icon': '🎯',
              'route': '/catalogue?category=Pendants',
            },
            {
              'name': 'Mangalsutra',
              'icon': '💛',
              'route': '/catalogue?category=Mangalsutra',
            },
            {
              'name': 'Solitaires',
              'icon': '💎',
              'route': '/catalogue?category=Solitaires',
            },
            {
              'name': 'Coins & Bars',
              'icon': '🪙',
              'route': '/catalogue?category=Gold%20Coins%20%26%20Bars',
            },
            {
              'name': 'Wholesale Deals',
              'icon': '🏷️',
              'route': '/catalogue?sort=Discount',
            },
          ];

    return Container(
      height: 116,
      decoration: BoxDecoration(
        color: AppPalette.surface,
        border: Border(
          top: BorderSide(color: AppPalette.divider),
          bottom: BorderSide(color: AppPalette.divider),
        ),
      ),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenH,
          vertical: 4,
        ),
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 20),
        itemBuilder: (context, index) {
          final cat = categories[index];
          return Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => navTo(context, cat['route']!),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(
                          color: const Color(0xFFFDE68A),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFFD4AF37,
                            ).withValues(alpha: 0.15),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        cat['icon']!,
                        style: const TextStyle(fontSize: 22),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      cat['name']!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEnterpriseTrustMatrix(BuildContext context) {
    final assurances = [
      {
        'icon': Icons.verified,
        'title': '100% BIS Hallmarked',
        'desc':
            'Govt. 6-digit laser HUID on all gold articles for certified purity.',
      },
      {
        'icon': Icons.balance,
        'title': 'Net Weight Billing Guarantee',
        'desc':
            'Zero stone or lacquer deductions. Pay strictly for net precious gold.',
      },
      {
        'icon': Icons.local_shipping,
        'title': 'Fully Insured Transit',
        'desc':
            'Tamper-evident armoured delivery partners with doorstep real-time OTP.',
      },
      {
        'icon': Icons.currency_exchange,
        'title': 'Lifetime Value & Buyback',
        'desc':
            '100% exchange on gold metal value at prevailing daily MCX bullion rates.',
      },
    ];

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFFF4FAF9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFD6C2A3).withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.shield_outlined, color: Color(0xFF0D5C58), size: 22),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'THE ATELIER JEWELLERY ASSURANCE',
                  style: TextStyle(
                    color: Color(0xFF0D5C58),
                    fontSize: 15,
                    fontFamily: 'serif',
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final isDesktop = constraints.maxWidth >= 800;
              return Wrap(
                spacing: 24,
                runSpacing: 20,
                children: assurances.map((item) {
                  return SizedBox(
                    width: isDesktop
                        ? (constraints.maxWidth - 72) / 4
                        : (constraints.maxWidth - 24) / 2,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0E6D2),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFD6C2A3),
                            ),
                          ),
                          child: Icon(
                            item['icon'] as IconData,
                            color: const Color(0xFF0D5C58),
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item['title'] as String,
                                style: const TextStyle(
                                  color: Color(0xFF2D231D),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item['desc'] as String,
                                style: const TextStyle(
                                  color: Color(0xFF6B5D50),
                                  fontSize: 11.5,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// The shop's live offers, published straight onto the home screen.
///
/// A coupon an owner creates in the console is worth nothing until a buyer
/// can see it, so this strip mirrors `CommerceStore.coupons` — live and
/// unexhausted ones only — as tappable chips. Tapping one copies the code
/// and points the shopper at the bag, where it gets applied.
class _HomeOffersStrip extends StatelessWidget {
  const _HomeOffersStrip({required this.coupons});

  final List<Coupon> coupons;

  @override
  Widget build(BuildContext context) {
    final live =
        coupons.where((c) => c.isLive && !c.isExhausted).take(8).toList();
    if (live.isEmpty) return const SizedBox.shrink();

    final accent = context.read<BusinessConfigProvider>().config.primaryColor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
          child: Row(
            children: [
              const Icon(
                Icons.local_offer_outlined,
                size: 14,
                color: AppPalette.goldDark,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'OFFERS FOR YOU',
                style: AppTypography.eyebrow.copyWith(
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700,
                  color: AppPalette.goldDark,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () => navTo(context, '/coupons'),
                borderRadius: AppRadius.allXs,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.xxs,
                  ),
                  child: Text(
                    'View all',
                    style: AppTypography.label.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        SizedBox(
          height: 58,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenH,
            ),
            itemCount: live.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, i) =>
                _OfferChip(coupon: live[i], accent: accent),
          ),
        ),
      ],
    );
  }
}

/// One offer: what you save, what it needs, and the code itself. Tapping
/// copies the code — the buyer still applies it in the bag, exactly like a
/// code typed by hand, so there is one redemption path, not two.
class _OfferChip extends StatelessWidget {
  const _OfferChip({required this.coupon, required this.accent});

  final Coupon coupon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final off = coupon.flatOffInr;
    return InkWell(
      borderRadius: AppRadius.allSm,
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: coupon.code));
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                '${coupon.code} copied — paste it in your bag at checkout',
              ),
            ),
          );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: AppPalette.goldLight,
          borderRadius: AppRadius.allSm,
          border: Border.all(color: accent.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  off > 0
                      ? '${Pricing.money(off)} off'
                      : 'Exclusive offer',
                  style: AppTypography.label.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppPalette.goldDark,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  coupon.minSubtotal > 0
                      ? 'on orders above ${Pricing.money(coupon.minSubtotal)}'
                      : 'on any order',
                  style: AppTypography.overline.copyWith(
                    color: AppPalette.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(width: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: AppRadius.allPill,
              ),
              child: Text(
                coupon.code,
                style: AppTypography.label.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Applies [topGap] above [child] ONLY when [child] renders non-zero height,
/// collapsing to `Size.zero` automatically if [child] is `SizedBox.shrink()`.
class _CollapsibleSectionSpacing extends SingleChildRenderObjectWidget {
  const _CollapsibleSectionSpacing({
    required this.topGap,
    required super.child,
  });

  final double topGap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCollapsibleSectionSpacing(topGap: topGap);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderCollapsibleSectionSpacing renderObject,
  ) {
    renderObject.topGap = topGap;
  }
}

class _RenderCollapsibleSectionSpacing extends RenderShiftedBox {
  _RenderCollapsibleSectionSpacing({required double topGap})
    : _topGap = topGap,
      super(null);

  double _topGap;
  double get topGap => _topGap;
  set topGap(double value) {
    if (_topGap == value) return;
    _topGap = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.smallest;
      return;
    }
    c.layout(constraints.loosen(), parentUsesSize: true);
    final pd = c.parentData! as BoxParentData;
    if (c.size.height <= 0.5) {
      pd.offset = Offset.zero;
      size = constraints.constrain(Size(c.size.width, 0));
      return;
    }
    pd.offset = Offset(0, _topGap);
    size = constraints.constrain(Size(c.size.width, c.size.height + _topGap));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final c = child;
    if (c == null) return constraints.smallest;
    final childSize = c.getDryLayout(constraints.loosen());
    if (childSize.height <= 0.5) {
      return constraints.constrain(Size(childSize.width, 0));
    }
    return constraints.constrain(Size(childSize.width, childSize.height + _topGap));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final c = child;
    if (c == null || c.size.height <= 0.5) return;
    final pd = c.parentData! as BoxParentData;
    context.paintChild(c, offset + pd.offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final c = child;
    if (c == null || c.size.height <= 0.5) return false;
    final pd = c.parentData! as BoxParentData;
    return result.addWithPaintOffset(
      offset: pd.offset,
      position: position,
      hitTest: (res, transformed) => c.hitTest(res, position: transformed),
    );
  }
}
