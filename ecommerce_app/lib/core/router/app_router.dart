import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../features/auth/providers/auth_provider.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/cart/screens/cart_screen.dart';
import '../../features/catalogue/screens/catalogue_screen.dart';
import '../../features/checkout/order_success_screen.dart';
import '../../features/checkout/screens/checkout_screen.dart';
import '../../features/config/screens/business_config_screen.dart';
import '../../features/config/screens/business_rules_screen.dart';
import '../../features/customer/screens/customer_custom_order_screen.dart';
import '../../features/kaarigar/screens/kaarigar_portal_screen.dart';
import '../../features/kaarigar/screens/kaarigar_workbench_screen.dart';
import '../../features/main_screen.dart';
import '../../features/notifications/screens/notifications_screen.dart';
import '../../features/orders/screens/erp_order_detail_screen.dart';
import '../../features/orders/screens/order_detail_screen.dart';
import '../../features/orders/screens/orders_screen.dart';
import '../../features/owner/screens/owner_billing_history_screen.dart';
import '../../features/owner/screens/owner_billing_screen.dart';
import '../../features/owner/screens/owner_due_payments_screen.dart';
import '../../features/owner/screens/owner_categories_screen.dart';
import '../../features/owner/screens/owner_collections_screen.dart';
import '../../features/owner/screens/owner_company_screen.dart';
import '../../features/owner/screens/owner_coupons_screen.dart';
import '../../features/owner/screens/owner_customer_form_screen.dart';
import '../../features/owner/screens/owner_customers_screen.dart';
import '../../features/owner/screens/owner_dashboard_screen.dart';
import '../../features/owner/screens/owner_delivery_options_screen.dart';
import '../../features/owner/screens/owner_gold_rate_screen.dart';
import '../../features/owner/screens/owner_home_builder_screen.dart';
import '../../features/owner/screens/owner_hsn_master_screen.dart';
import '../../features/owner/screens/owner_invoices_screen.dart';
import '../../features/owner/screens/owner_masters_screen.dart';
import '../../features/owner/screens/owner_order_detail_screen.dart';
import '../../features/owner/screens/owner_order_review_screen.dart';
import '../../features/owner/screens/owner_orders_screen.dart';
import '../../features/owner/screens/owner_packing_shipping_screen.dart';
import '../../features/owner/screens/owner_product_form_screen.dart';
import '../../features/owner/screens/owner_products_screen.dart';
import '../../features/owner/screens/owner_reports_screen.dart';
import '../../features/owner/screens/owner_kaarigars_screen.dart';
import '../../features/owner/screens/owner_sales_returns_screen.dart';
import '../../features/owner/screens/owner_settings_screen.dart';
import '../../features/owner/screens/owner_sku_settings_screen.dart';
import '../../features/owner/screens/owner_staff_screen.dart';
import '../../features/owner/screens/owner_shell.dart';
import '../../features/owner/screens/owner_transport_stocks_screen.dart';
import '../../features/owner/screens/owner_transport_creation_screen.dart';
import '../../features/owner/screens/owner_workshop_consumption_screen.dart';
import '../../features/owner/screens/owner_workshop_screen.dart';
import '../../features/product/screens/product_detail_screen.dart';
import '../../features/profile/screens/addresses_screen.dart';
import '../../features/profile/screens/coupons_screen.dart';
import '../../features/profile/screens/loyalty_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/settings/screens/appearance_settings_screen.dart';
import '../../features/shell/section_screen.dart';
import '../../features/shell/store_shell.dart';
import '../../features/shell/bottom_bar.dart';
import '../../core/store/commerce_store.dart';
import '../../core/store/erp_store.dart';
import '../../core/navigation/nav_helpers.dart';
import '../../features/wishlist/screens/wishlist_screen.dart';
import '../../features/ui_lab/screens/ui_lab_screen.dart';
import '../../core/models/user.dart';

/// Reachable before signing in: the launch flow and the shop setup screens.
const Set<String> _publicPaths = {
  '/',
  '/login',
  '/register',
  '/config',
  '/business-rules',
  '/ui-lab',
};

/// Smooth spring/jelly page transition used across storefront screens so route
/// changes (Home -> Category -> Product Detail -> Back -> Orders) settle with
/// fluid elastic motion instead of a harsh cut.
CustomTransitionPage<void> _jellyPage(
  GoRouterState state,
  Widget child,
) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 420),
    reverseTransitionDuration: const Duration(milliseconds: 300),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final fade = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      final spring = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: fade,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.03),
            end: Offset.zero,
          ).animate(spring),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.965, end: 1.0).animate(spring),
            child: child,
          ),
        ),
      );
    },
  );
}

/// Root navigator key shared by overlays (search, mini-cart) that must open
/// from app-level keyboard shortcuts above any route.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'root',
);

/// Builds the router with a role guard bound to [auth].
///
/// `refreshListenable` is the important part: when someone signs in or out,
/// every route in flight is re-evaluated, so a customer who taps a bookmarked
/// `/owner/...` link is sent to their own home instead of seeing a seller
/// screen they have no business seeing.
GoRouter buildAppRouter({required AuthProvider auth, ErpStore? erpStore}) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/',
    refreshListenable: Listenable.merge([auth, ?erpStore]),
    redirect: (context, state) {
      final erp = erpStore ?? Provider.of<ErpStore?>(context, listen: false);
      final canViewStorefront =
          erp?.canAccess(
            isOwner: auth.role == UserRole.owner,
            screen: 'storefront',
          ) ??
          false;
      return guardLocation(
        auth,
        state.matchedLocation,
        canViewStorefront: canViewStorefront,
      );
    },
    errorBuilder: (context, state) => _RouteFallback(state: state),
    routes: [
      GoRoute(path: '/', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/config',
        builder: (context, state) => const BusinessConfigScreen(),
      ),
      GoRoute(
        path: '/business-rules',
        builder: (context, state) => const BusinessRulesScreen(),
      ),
      GoRoute(
        path: '/kaarigar',
        builder: (context, state) => const KaarigarPortalScreen(),
        routes: [
          GoRoute(
            path: 'workbench',
            builder: (context, state) => const KaarigarWorkbenchScreen(),
          ),
        ],
      ),

      // ----------------------------------------------------- seller console
      ShellRoute(
        builder: (context, state, child) =>
            OwnerShell(currentLocation: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: '/owner',
            builder: (context, state) => const OwnerDashboardScreen(),
          ),
          GoRoute(
            path: '/owner/products',
            builder: (context, state) => const OwnerProductsScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) =>
                    const OwnerProductFormScreen(productId: null),
              ),
              GoRoute(
                path: ':id/edit',
                builder: (context, state) => OwnerProductFormScreen(
                  productId: state.pathParameters['id'],
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/owner/orders',
            builder: (context, state) => const OwnerOrdersScreen(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (context, state) => OwnerOrderDetailScreen(
                  orderId: state.pathParameters['id'] ?? '',
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/owner/categories',
            builder: (context, state) => const OwnerCategoriesScreen(),
          ),
          GoRoute(
            path: '/owner/storefront-preview',
            redirect: (context, state) => '/app',
          ),
          GoRoute(
            path: '/owner/collections',
            builder: (context, state) => const OwnerCollectionsScreen(),
          ),
          GoRoute(
            path: '/owner/home-builder',
            builder: (context, state) => const OwnerHomeBuilderScreen(),
          ),
          GoRoute(
            path: '/owner/coupons',
            builder: (context, state) => const OwnerCouponsScreen(),
          ),
          GoRoute(
            path: '/owner/gold-rate',
            builder: (context, state) => const OwnerGoldRateScreen(),
          ),
          GoRoute(
            path: '/owner/masters',
            builder: (context, state) => const OwnerMastersScreen(),
          ),
          GoRoute(
            path: '/owner/masters/hsn',
            builder: (context, state) => const OwnerHsnMasterScreen(),
          ),
          GoRoute(
            path: '/owner/customers',
            builder: (context, state) => const OwnerCustomersScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => const OwnerCustomerFormScreen(),
              ),
              GoRoute(
                path: ':id/edit',
                builder: (context, state) => OwnerCustomerFormScreen(
                  customerId: state.pathParameters['id'],
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/owner/reports',
            builder: (context, state) => const OwnerReportsScreen(),
          ),
          GoRoute(
            path: '/owner/staff',
            builder: (context, state) => const OwnerStaffScreen(),
          ),
          GoRoute(
            path: '/owner/kaarigars',
            builder: (context, state) => const OwnerKaarigarsScreen(),
          ),
          GoRoute(
            path: '/owner/billing',
            builder: (context, state) => const OwnerBillingScreen(),
            routes: [
              GoRoute(
                path: 'due-payments',
                builder: (context, state) => const OwnerDuePaymentsScreen(),
              ),
              GoRoute(
                path: 'returns',
                builder: (context, state) => const OwnerSalesReturnsScreen(),
              ),
              GoRoute(
                path: 'history',
                builder: (context, state) => const OwnerBillingHistoryScreen(),
              ),
            ],
          ),
          GoRoute(
            path: '/owner/workshop',
            builder: (context, state) => const OwnerWorkshopScreen(),
            routes: [
              GoRoute(
                path: 'consumption',
                builder: (context, state) =>
                    const OwnerWorkshopConsumptionScreen(),
              ),
            ],
          ),
          GoRoute(
            path: '/owner/order-review',
            builder: (context, state) => const OwnerOrderReviewScreen(),
          ),
          GoRoute(
            path: '/owner/transport-stocks',
            builder: (context, state) => const OwnerTransportStocksScreen(),
          ),
          GoRoute(
            path: '/owner/transport-create',
            builder: (context, state) => const OwnerTransportCreationScreen(),
          ),
          GoRoute(
            path: '/owner/packing-shipping',
            builder: (context, state) => const OwnerPackingShippingScreen(),
          ),
          GoRoute(
            path: '/owner/delivery-options',
            builder: (context, state) => const OwnerDeliveryOptionsScreen(),
          ),
          GoRoute(
            path: '/owner/company',
            builder: (context, state) => const OwnerCompanyScreen(),
            routes: [
              GoRoute(
                path: 'sku',
                builder: (context, state) => const OwnerSkuSettingsScreen(),
              ),
            ],
          ),
          GoRoute(
            path: '/owner/invoices',
            builder: (context, state) => const OwnerInvoicesScreen(),
          ),
          GoRoute(
            path: '/owner/settings',
            builder: (context, state) => const OwnerSettingsScreen(),
          ),
          GoRoute(
            path: '/owner/notifications',
            builder: (context, state) =>
                const NotificationsScreen(embeddedInOwner: true),
          ),
        ],
      ),

      GoRoute(
        path: '/checkout',
        builder: (context, state) => const CheckoutScreen(),
      ),

      // ---------------------------------------------------------- storefront
      ShellRoute(
        pageBuilder: (context, state, child) {
          final path = state.uri.path;
          final isCompact = MediaQuery.sizeOf(context).width < 768;
          int tabIndex = 0;
          if (path.startsWith('/catalogue') ||
              path.startsWith('/bestsellers') ||
              path.endsWith('-products')) {
            tabIndex = 1;
          } else if (path == '/cart' || path == '/shopping-cart') {
            tabIndex = 2;
          } else if (path == '/custom-orders') {
            tabIndex = 3;
          } else if (path == '/profile' ||
              path == '/addresses' ||
              path == '/orders' ||
              path == '/account' ||
              path == '/coupons' ||
              path == '/loyalty' ||
              path == '/notifications' ||
              path == '/settings') {
            tabIndex = 4;
          }

          return NoTransitionPage(
            key: const ValueKey('storefront-shell'),
            child: StoreShell(
              bottomBar: isCompact
                  ? Consumer<CommerceStore>(
                      builder: (context, store, _) => BottomBar(
                        selectedIndex: tabIndex,
                        onSelect: (index) {
                          switch (index) {
                            case 0:
                              navTo(context, '/app');
                              break;
                            case 1:
                              navTo(context, '/catalogue');
                              break;
                            case 2:
                              navTo(context, '/cart');
                              break;
                            case 3:
                              navTo(context, '/custom-orders');
                              break;
                            case 4:
                              navTo(context, '/profile');
                              break;
                          }
                        },
                        cartCount: store.cartCount,
                        onCart: () => navTo(context, '/cart'),
                      ),
                    )
                  : null,
              body: child,
            ),
          );
        },
        routes: [
          GoRoute(
            path: '/app',
            pageBuilder: (context, state) =>
                _jellyPage(state, const MainScreen()),
          ),
          GoRoute(
            path: '/catalogue',
            pageBuilder: (context, state) {
              final query = state.uri.queryParameters;
              return _jellyPage(
                state,
                CatalogueScreen(
                  initialCategory: query['category'],
                  initialQuery: query['search'],
                  initialSort: query['sort'],
                  priceMin: int.tryParse(query['min'] ?? ''),
                  priceMax: int.tryParse(query['max'] ?? ''),
                  initialMetal: query['metal'],
                ),
              );
            },
          ),
          GoRoute(
            path: '/bestsellers',
            pageBuilder: (context, state) => _jellyPage(
              state,
              const CatalogueScreen(initialSort: 'Best sellers'),
            ),
          ),
          GoRoute(
            path: '/product/:id',
            pageBuilder: (context, state) => _jellyPage(
              state,
              ProductDetailScreen(
                productId: state.pathParameters['id'] ?? 'p0',
              ),
            ),
          ),
          GoRoute(
            path: '/wishlist',
            pageBuilder: (context, state) =>
                _jellyPage(state, const WishlistScreen()),
          ),
          GoRoute(
            path: '/cart',
            pageBuilder: (context, state) =>
                _jellyPage(state, const CartScreen()),
          ),
          GoRoute(
            path: '/orders',
            pageBuilder: (context, state) => _jellyPage(
              state,
              OrdersScreen(initialTab: state.uri.queryParameters['tab']),
            ),
          ),
          GoRoute(
            path: '/custom-orders',
            pageBuilder: (context, state) =>
                _jellyPage(state, const CustomerCustomOrderScreen()),
          ),
          GoRoute(
            path: '/order/:id',
            pageBuilder: (context, state) => _jellyPage(
              state,
              OrderDetailScreen(
                orderId: state.pathParameters['id'] ?? '',
              ),
            ),
          ),
          GoRoute(
            path: '/erp-order/:id',
            pageBuilder: (context, state) => _jellyPage(
              state,
              ErpOrderCustomerDetailScreen(
                orderId: state.pathParameters['id'] ?? '',
              ),
            ),
          ),
          GoRoute(
            path: '/order-success/:id',
            pageBuilder: (context, state) => _jellyPage(
              state,
              OrderSuccessScreen(
                orderId: state.pathParameters['id'] ?? '',
              ),
            ),
          ),
          GoRoute(
            path: '/profile',
            pageBuilder: (context, state) =>
                _jellyPage(state, const ProfileScreen(showAppBar: false)),
          ),
          GoRoute(
            path: '/notifications',
            pageBuilder: (context, state) =>
                _jellyPage(state, const NotificationsScreen()),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) =>
                _jellyPage(state, const AppearanceSettingsScreen()),
          ),
          GoRoute(
            path: '/addresses',
            pageBuilder: (context, state) =>
                _jellyPage(state, const AddressesScreen()),
          ),
          GoRoute(
            path: '/loyalty',
            pageBuilder: (context, state) =>
                _jellyPage(state, const LoyaltyScreen()),
          ),
          GoRoute(
            path: '/coupons',
            pageBuilder: (context, state) =>
                _jellyPage(state, const CouponsScreen()),
          ),

          // UI Lab - Customer-facing component viewer and feedback system
          GoRoute(
            path: '/ui-lab',
            pageBuilder: (context, state) =>
                _jellyPage(state, const UiLabScreen()),
          ),

          // ------------------------------------------- §4.3 alias & band paths
          GoRoute(
            path: '/shopping-cart',
            pageBuilder: (context, state) =>
                _jellyPage(state, const CartScreen()),
          ),
          GoRoute(
            path: '/account',
            pageBuilder: (context, state) =>
                _jellyPage(state, const ProfileScreen(showAppBar: false)),
          ),
          GoRoute(
            path: '/20k-products',
            pageBuilder: (context, state) => _jellyPage(
              state,
              const CatalogueScreen(priceMax: 20000),
            ),
          ),
          GoRoute(
            path: '/30k-products',
            pageBuilder: (context, state) => _jellyPage(
              state,
              const CatalogueScreen(priceMax: 30000),
            ),
          ),
          GoRoute(
            path: '/50k-products',
            pageBuilder: (context, state) => _jellyPage(
              state,
              const CatalogueScreen(priceMax: 50000),
            ),
          ),
          GoRoute(
            path: '/above-50k',
            pageBuilder: (context, state) => _jellyPage(
              state,
              const CatalogueScreen(priceMin: 50001),
            ),
          ),
          // Legacy USD bands (US locale) redirect to the nearest INR band.
          GoRoute(
            path: '/500-dollar-products',
            redirect: (context, state) => '/50k-products',
          ),
          GoRoute(
            path: '/1000-dollar-products',
            redirect: (context, state) => '/above-50k',
          ),
          GoRoute(
            path: '/2000-dollar-products',
            redirect: (context, state) => '/above-50k',
          ),
          GoRoute(
            path: '/above-2000-dollar-products',
            redirect: (context, state) => '/above-50k',
          ),
          // Footer extra: the old product list is the PLP itself.
          GoRoute(
            path: '/product-list',
            redirect: (context, state) => '/catalogue',
          ),
          // --------------------------------------------- catch-all shop paths
          // Declared last so every explicit route above wins the match.
          GoRoute(
            path: '/:slug',
            pageBuilder: (context, state) =>
                _jellyPage(state, SectionScreen(path: state.matchedLocation)),
          ),
          GoRoute(
            path: '/:slug/:facet',
            pageBuilder: (context, state) =>
                _jellyPage(state, SectionScreen(path: state.matchedLocation)),
          ),
          GoRoute(
            path: '/:slug/:facet/:sub',
            pageBuilder: (context, state) =>
                _jellyPage(state, SectionScreen(path: state.matchedLocation)),
          ),
        ],
      ),
    ],
  );
}

/// Decides where [location] is allowed to land for the signed-in [auth].
///
/// Returns `null` to allow the navigation, or the path to redirect to.
/// Exposed so the whole matrix can be asserted directly rather than only
/// through a pumped widget tree.
String? guardLocation(
  AuthProvider auth,
  String location, {
  bool canViewStorefront = true,
}) {
  // The splash screen navigates on its own timer while the session is read
  // back, and it is public, so it never needs correcting.
  if (location == '/') return null;
  if (auth.isRestoring) return null;

  final isAuthPage = location == '/login' || location == '/register';
  final isPublic = _publicPaths.contains(location);

  if (!auth.isSignedIn) {
    return (isPublic || isAuthPage) ? null : '/login';
  }

  final role = auth.role ?? UserRole.customer;

  // Someone already signed in has no reason to sit on a sign-in form.
  if (isAuthPage) return role.homePath;

  // Owners and kaarigars can browse the same customer storefront as shoppers,
  // while each operational console remains restricted to its own role.
  if (role == UserRole.owner) {
    if (location.startsWith('/kaarigar')) return role.homePath;
    final isOwnerUtility = {
      '/',
      '/config',
      '/business-rules',
      '/ui-lab',
    }.contains(location);
    if (!canViewStorefront &&
        !location.startsWith('/owner') &&
        !isOwnerUtility) {
      return role.homePath;
    }
    return null;
  }
  if (role == UserRole.kaarigar) {
    return location.startsWith('/owner') ? role.homePath : null;
  }

  // A shopper is never allowed into an operational console.
  if (location.startsWith('/owner') || location.startsWith('/kaarigar')) {
    return '/app';
  }
  return null;
}

/// Friendly landing for a link that does not exist, rather than a red screen.
class _RouteFallback extends StatelessWidget {
  const _RouteFallback({required this.state});

  final GoRouterState state;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Page not found')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.explore_off_outlined, size: 56),
              const SizedBox(height: 16),
              Text(
                '${state.matchedLocation} does not exist',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () {
                  // `read` inside the handler: the destination is only known
                  // once the button is tapped, not when the page is built.
                  final auth = context.read<AuthProvider>();
                  context.go(auth.isSignedIn ? auth.homePath : '/login');
                },
                child: const Text('Take me back'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
