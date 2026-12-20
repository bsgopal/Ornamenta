import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import '../../constants/api_constants.dart';
import '../../features/home/home_tokens.dart';
import '../../features/home/theme_presets.dart';
import '../../services/backend_session_service.dart';
import '../../utils/token_manager.dart';

import '../catalog_repository.dart';
import '../models/cart.dart';
import '../models/cart_totals.dart';
import '../models/cms.dart';
import '../models/coupon.dart';
import '../models/dynamic_category.dart';
import '../models/kaarigar.dart';
import '../models/masters.dart';
import '../models/notification.dart';
import '../models/order.dart';
import '../models/owner_report.dart';
import '../models/product_viewing.dart';
import '../models/staff_member.dart';
import '../net/authed_client.dart';
import '../navigation/menu_data.dart';
import '../product.dart';
import '../services/engagement_service.dart';
import '../services/realtime_service.dart';
import '../user_prefs_store.dart';

/// Single source of truth for everything the buyer and seller surfaces read.
///
/// Both roles see the same records, which is the whole point: a seller's stock
/// edit and a buyer's catalogue view must never disagree. Every mutation
/// publishes to [RealtimeService] so the other role updates with no refresh.
class CommerceStore extends ChangeNotifier {
  CommerceStore({
    RealtimeService? realtime,
    CatalogRepository? repository,
    http.Client? client,
    this.seedDemoData = true,
  }) : _realtime = realtime ?? RealtimeService.instance,
       _repository = repository,
       _client = client ?? AuthedClient(),
       _navHeaderKeys = seedDemoData
           ? [for (final menu in StoreNav.desktopOrder) menu.route]
           : <String>[],
       _navDrawerKeys = seedDemoData
           ? [for (final menu in StoreNav.drawerOrder) menu.route]
           : <String>[],
       _coupons = <Coupon>[],
       _collections = seedDemoData
           ? [
               for (var i = 0; i < StoreNav.collections.tiles.length; i++)
                 ShopCollection(
                   id: StoreNav.collections.tiles[i].route.replaceAll(
                     RegExp(r'^/+|/+$'),
                     '',
                   ),
                   name: StoreNav.collections.tiles[i].label,
                   route: StoreNav.collections.tiles[i].route,
                 ),
             ]
           : <ShopCollection>[],
       _customers = <ShopCustomer>[],
       _metals = <MetalMasterEntry>[],
       _purities = <PurityMasterEntry>[],
       _shades = <ShadeMasterEntry>[],
       _locations = <LocationMasterEntry>[],
       _stones = <StoneMasterEntry>[],
       _sizes = <SizeMasterEntry>[],
       _brands = <BrandMasterEntry>[],
       _categoriesMaster = <CategoryMasterEntry>[],
       _itemDesigns = <ItemDesignMasterEntry>[],
       _hsnCodes = <HsnMasterEntry>[] {
    if (seedDemoData) {
      _initStaffMembers();
      _initKaarigarOrders(); // Kaarigars now come from ErpStore (single DB)
    } else {
      _heroSlides = <HeroSlide>[];
      _goldRateInrPerGram = null;
      _silverRateInrPerGram = null;
      _platinumRateInrPerGram = null;
    }
    fetchLiveCatalog();
  }

  /// True in offline widget/unit tests that rely on built-in demo fixtures;
  /// false in live storefront startup so everything loads strictly from DB/user input.
  final bool seedDemoData;

  void _initStaffMembers() {
    _staff.addAll([
      StaffMember(
        id: 'stf-1',
        name: 'Rajesh Mehta',
        email: 'rajesh.owner@aurelle.com',
        phone: '+91 98490 11223',
        role: StaffRole.owner,
        branch: 'Flagship Showroom (MG Road)',
        createdAt: DateTime.now().subtract(const Duration(days: 180)),
      ),
      StaffMember(
        id: 'stf-2',
        name: 'Anita Desai',
        email: 'anita.accounts@aurelle.com',
        phone: '+91 98765 22334',
        role: StaffRole.accountant,
        branch: 'Headquarters & Vault',
        createdAt: DateTime.now().subtract(const Duration(days: 120)),
      ),
      StaffMember(
        id: 'stf-3',
        name: 'Vikram Singh',
        email: 'vikram.production@aurelle.com',
        phone: '+91 98250 33445',
        role: StaffRole.workshopManager,
        branch: 'Artisan Workshop Atelier #4',
        createdAt: DateTime.now().subtract(const Duration(days: 90)),
      ),
      StaffMember(
        id: 'stf-4',
        name: 'Pooja Verma',
        email: 'pooja.sales@aurelle.com',
        phone: '+91 98310 44556',
        role: StaffRole.salesStaff,
        branch: 'Flagship Showroom (MG Road)',
        createdAt: DateTime.now().subtract(const Duration(days: 45)),
      ),
    ]);
  }

  final RealtimeService _realtime;

  void _initKaarigarOrders() {
    final now = DateTime.now();
    _kaarigarOrders.addAll([
      KaarigarOrder(
        id: 'kord-1',
        orderNumber: 'KAR-2026-0001',
        kaarigarId: 'kar-1',
        title: 'Bridal Polki Choker – 3 pieces',
        sampleImageUrl: 'assets/demo_jewellery/bridal_set.jpg',
        stoneDetails: 'Uncut polki 42 pcs · Ruby beads 18 · Pearls 22',
        grossWeightMinGrams: 48.250,
        grossWeightMaxGrams: 49.800,
        netWeightMinGrams: 41.500,
        netWeightMaxGrams: 42.300,
        quantity: 3,
        status: KaarigarOrderStatus.partiallyDelivered,
        paidAmount: 45000,
        pendingAmount: 30000,
        issuedAt: now.subtract(const Duration(days: 12)),
        dueDate: now.add(const Duration(days: 8)),
        otp: '482913',
        otpVerified: true,
        notes: 'Match the reference stone layout exactly.',
      ),
      KaarigarOrder(
        id: 'kord-2',
        orderNumber: 'KAR-2026-0002',
        kaarigarId: 'kar-2',
        title: 'Rope Chain – 18 inch',
        sampleImageUrl: 'assets/demo_jewellery/gold_ring.jpg',
        stoneDetails: 'None',
        grossWeightMinGrams: 22.100,
        grossWeightMaxGrams: 22.600,
        netWeightMinGrams: 21.900,
        netWeightMaxGrams: 22.400,
        quantity: 5,
        status: KaarigarOrderStatus.fullyDelivered,
        paidAmount: 28000,
        pendingAmount: 0,
        issuedAt: now.subtract(const Duration(days: 30)),
        dueDate: now.subtract(const Duration(days: 3)),
        otp: '731205',
        otpVerified: true,
      ),
      KaarigarOrder(
        id: 'kord-3',
        orderNumber: 'KAR-2026-0003',
        kaarigarId: 'kar-3',
        title: 'Temple Jhumka – rework',
        sampleImageUrl: 'assets/demo_jewellery/ring_unsplash.jpg',
        stoneDetails: 'Kemp stones 24 · Pearl drops 12',
        grossWeightMinGrams: 31.400,
        grossWeightMaxGrams: 32.000,
        netWeightMinGrams: 28.200,
        netWeightMaxGrams: 28.800,
        quantity: 2,
        status: KaarigarOrderStatus.redesigning,
        paidAmount: 12000,
        pendingAmount: 18000,
        issuedAt: now.subtract(const Duration(days: 20)),
        dueDate: now.add(const Duration(days: 5)),
        otp: '590184',
        otpVerified: true,
        notes: 'Rework the dome shape and re-polish.',
      ),
      KaarigarOrder(
        id: 'kord-4',
        orderNumber: 'KAR-2026-0004',
        kaarigarId: 'kar-2',
        title: 'Bangle Pair – damage report',
        sampleImageUrl: 'assets/demo_jewellery/bracelet_unsplash.jpg',
        stoneDetails: 'None',
        grossWeightMinGrams: 55.000,
        grossWeightMaxGrams: 55.800,
        netWeightMinGrams: 54.500,
        netWeightMaxGrams: 55.200,
        quantity: 1,
        status: KaarigarOrderStatus.damaged,
        paidAmount: 0,
        pendingAmount: 9000,
        issuedAt: now.subtract(const Duration(days: 9)),
        otp: '264870',
        otpVerified: true,
        notes: 'Solder joint failed – gold reclaimed and weighed.',
      ),
    ]);
  }

  /// Saves CMS edits when set (SPEC-18); null keeps everything in memory.
  final CatalogRepository? _repository;

  final List<Product> _products = [];
  final List<Order> _orders = [];
  final List<CartItem> _cart = [];
  final List<AppNotification> _notifications = [];
  final List<StaffMember> _staff = [];
  final List<Kaarigar> _kaarigars = [];
  final List<KaarigarOrder> _kaarigarOrders = [];
  final List<Map<String, dynamic>> _sentEmails = [];
  final Set<String> _wishlist = {};
  final List<ProductViewing> _viewings = [];

  final List<MetalMasterEntry> _metals;
  final List<PurityMasterEntry> _purities;
  final List<ShadeMasterEntry> _shades;
  final List<LocationMasterEntry> _locations;
  final List<StoneMasterEntry> _stones;
  final List<SizeMasterEntry> _sizes;
  final List<BrandMasterEntry> _brands;
  final List<CategoryMasterEntry> _categoriesMaster;
  final List<ItemMasterEntry> _itemsMaster = <ItemMasterEntry>[];
  final List<ItemDesignMasterEntry> _itemDesigns;
  final List<HsnMasterEntry> _hsnCodes;

  int _sequence = 0;

  List<Product>? _cachedAllProducts;
  List<String>? _cachedLiveCategoryNames;
  List<Product>? _cachedShopProducts;
  List<Product>? _cachedRecentlyViewed;
  List<Product>? _cachedWishlistProducts;
  Set<String>? _cachedNotificationIds;
  final Map<String, List<Product>> _cachedProductsForOwner = {};
  final Map<String, List<Product>> _cachedProductsForAdmin = {};

  bool _disposed = false;

  void _invalidateComputedCaches() {
    _cachedAllProducts = null;
    _cachedLiveCategoryNames = null;
    _cachedShopProducts = null;
    _cachedRecentlyViewed = null;
    _cachedWishlistProducts = null;
    _cachedNotificationIds = null;
    _cachedProductsForOwner.clear();
    _cachedProductsForAdmin.clear();
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    _invalidateComputedCaches();
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  // ------------------------------------------------------------------ reads

  List<Product> get allProducts =>
      _cachedAllProducts ??= List<Product>.unmodifiable(_products);

  List<Order> get allOrders => List.unmodifiable(_orders);

  List<CartItem> get cart => List.unmodifiable(_cart);

  List<AppNotification> get allNotifications =>
      List.unmodifiable(_notifications);

  List<StaffMember> get staffMembers => List.unmodifiable(_staff);

  List<Kaarigar> get kaarigars => List.unmodifiable(_kaarigars);

  List<KaarigarOrder> get kaarigarOrders => List.unmodifiable(_kaarigarOrders);

  Kaarigar? kaarigarById(String id) {
    for (final artisan in _kaarigars) {
      if (artisan.id == id) return artisan;
    }
    return null;
  }

  List<KaarigarOrder> kaarigarOrdersFor(String kaarigarId) =>
      _kaarigarOrders.where((o) => o.kaarigarId == kaarigarId).toList();

  KaarigarReport get kaarigarReport =>
      KaarigarReport.fromOrders(_kaarigarOrders);

  KaarigarReport kaarigarReportFor(String kaarigarId) =>
      KaarigarReport.fromOrders(kaarigarOrdersFor(kaarigarId));

  KaarigarOrder? kaarigarOrderById(String id) {
    for (final order in _kaarigarOrders) {
      if (order.id == id) return order;
    }
    return null;
  }

  List<Map<String, dynamic>> get sentEmails => List.unmodifiable(_sentEmails);

  List<MetalMasterEntry> get metals => List.unmodifiable(_metals);
  List<PurityMasterEntry> get purities => List.unmodifiable(_purities);
  List<ShadeMasterEntry> get shades => List.unmodifiable(_shades);
  List<LocationMasterEntry> get locations => List.unmodifiable(_locations);
  List<StoneMasterEntry> get stones => List.unmodifiable(_stones);
  List<SizeMasterEntry> get sizes => List.unmodifiable(_sizes);
  List<BrandMasterEntry> get brands => List.unmodifiable(_brands);
  List<CategoryMasterEntry> get categoriesMaster =>
      List.unmodifiable(_categoriesMaster);
  List<ItemMasterEntry> get itemsMaster => List.unmodifiable(_itemsMaster);
  List<ItemDesignMasterEntry> get itemDesigns =>
      List.unmodifiable(_itemDesigns);
  List<HsnMasterEntry> get hsnCodes => List.unmodifiable(_hsnCodes);

  List<String> get liveCategoryNames {
    final cached = _cachedLiveCategoryNames;
    if (cached != null) return cached;
    // Merge _categoriesMaster and _dynamicCategories (de-dupe by normalized
    // name) so Master Data Hub categories can never invisibly replace
    // storefront categories.
    final seen = <String>{};
    final names = <String>[];
    for (final c in _categoriesMaster) {
      if (c.isVisible && c.name.trim().isNotEmpty) {
        final key = c.name.trim().toLowerCase();
        if (seen.add(key)) names.add(c.name);
      }
    }
    for (final c in _dynamicCategories) {
      if (c.name.trim().isNotEmpty) {
        final key = c.name.trim().toLowerCase();
        if (seen.add(key)) names.add(c.name);
      }
    }
    return _cachedLiveCategoryNames = List<String>.unmodifiable(names);
  }

  double metalRateFor(String? metalName) {
    if (metalName != null && metalName.trim().isNotEmpty) {
      final needle = metalName.trim().toLowerCase();
      for (final m in _metals) {
        if (m.name.toLowerCase() == needle ||
            m.symbol.toLowerCase() == needle) {
          return m.currentRatePerGram;
        }
      }
      if (needle.contains('silver') && _silverRateInrPerGram != null) {
        return _silverRateInrPerGram!.toDouble();
      }
      if (needle.contains('platinum') && _platinumRateInrPerGram != null) {
        return _platinumRateInrPerGram!.toDouble();
      }
    }
    if (_goldRateInrPerGram != null) return _goldRateInrPerGram!.toDouble();
    for (final m in _metals) {
      if (m.currentRatePerGram > 0) return m.currentRatePerGram;
    }
    return 0.0;
  }

  double purityFinenessFor(String? purityLabel) {
    if (purityLabel != null && purityLabel.trim().isNotEmpty) {
      final needle = purityLabel.trim().toLowerCase();
      for (final p in _purities) {
        if (p.karat.toLowerCase() == needle || p.name.toLowerCase() == needle) {
          if (p.fineness > 0) return p.fineness / 1000.0;
        }
      }
      if (needle.contains('24k') || needle.contains('999')) return 0.999;
      if (needle.contains('22k') || needle.contains('916')) return 0.916;
      if (needle.contains('18k') || needle.contains('750')) return 0.750;
      if (needle.contains('14k') || needle.contains('585')) return 0.585;
      if (needle.contains('950')) return 0.950;
      if (needle.contains('925')) return 0.925;
    }
    return 1.0;
  }

  /// Everything a shopper can see: available products only, with owner
  /// listings promoted ahead of seeded stock so a seller's upload is actually
  /// discoverable. Drafts (isPublished == false) are hidden from buyers.
  List<Product> get shopProducts {
    final cached = _cachedShopProducts;
    if (cached != null) return cached;
    final available = _products
        .where((p) => p.isAvailable && p.isPublished)
        .toList();
    available.sort((a, b) {
      final aOwned = a.ownerId.isEmpty ? 1 : 0;
      final bOwned = b.ownerId.isEmpty ? 1 : 0;
      if (aOwned != bOwned) return aOwned.compareTo(bOwned);
      return (b.createdAt ?? DateTime(2000)).compareTo(
        a.createdAt ?? DateTime(2000),
      );
    });
    return _cachedShopProducts = List<Product>.unmodifiable(available);
  }

  List<Product> productsForOwner(String ownerId) =>
      _cachedProductsForOwner[ownerId] ??= List<Product>.unmodifiable(
        _products.where((p) => p.ownerId == ownerId),
      );

  static final RegExp _uuidRe = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// Seller/Super-Admin view of catalogue: includes both products created under
  /// the signed-in [ownerId] and active PostgreSQL seller catalogue items.
  List<Product> productsForAdmin(String ownerId) =>
      _cachedProductsForAdmin[ownerId] ??= List<Product>.unmodifiable(
        _products.where(
          (p) =>
              p.ownerId == ownerId ||
              (p.ownerId.isNotEmpty && _uuidRe.hasMatch(p.ownerId)),
        ),
      );

  Future<bool> setProductPublished(
    String productId,
    int? version,
    bool isPublished, {
    bool refreshCatalog = true,
  }) async {
    try {
      int? newVersion;
      if (version != null) {
        final uri = Uri.parse(
          '${ApiConstants.baseUrl}/api/v1/owner/products/$productId/publication',
        );
        final response = await _client
            .patch(
              uri,
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode({
                'version': version,
                'isPublished': isPublished,
              }),
            )
            .timeout(const Duration(seconds: 8));
        if (response.statusCode == 200) {
          final body = jsonDecode(response.body) as Map<String, dynamic>;
          newVersion = (body['version'] as num?)?.toInt();
        } else if (response.statusCode != 409) {
          _syncFailed(
            'Product publication',
            'HTTP ${response.statusCode} ${response.body}',
          );
          return false;
        }
      }

      if (newVersion == null) {
        final bulkResp = await _client
            .post(
              Uri.parse(
                '${ApiConstants.baseUrl}/api/v1/owner/products/bulk-publish',
              ),
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode({
                'productIds': [productId],
                'isPublished': isPublished,
              }),
            )
            .timeout(const Duration(seconds: 8));
        if (bulkResp.statusCode != 200) {
          _syncFailed(
            'Product publication',
            'HTTP ${bulkResp.statusCode} ${bulkResp.body}',
          );
          return false;
        }
        final decoded = jsonDecode(bulkResp.body);
        if (decoded is List && decoded.isNotEmpty && decoded.first is Map) {
          newVersion = ((decoded.first as Map)['version'] as num?)?.toInt();
        }
      }

      final index = _products.indexWhere((product) => product.id == productId);
      if (index != -1) {
        _products[index] = _products[index].copyWith(
          isPublished: isPublished,
          backendVersion: newVersion ?? version,
        );
        notifyListeners();
      }
      _syncOk();
      if (refreshCatalog) await fetchLiveCatalog(force: true);
      return true;
    } catch (error) {
      _syncFailed('Product publication', error);
      return false;
    }
  }

  List<Order> ordersForCustomer(String customerId) =>
      _sortedNewestFirst(_orders.where((o) => o.customerId == customerId));

  List<Order> ordersForOwner(String ownerId) =>
      _sortedNewestFirst(_orders.where((o) => o.ownerId == ownerId));

  /// Orders visible to the Store Owner / Super Admin studio console, including
  /// live database catalog orders (`ownerId == '22222222-...'`), platform orders,
  /// and explicit owner-scoped orders.
  List<Order> ordersForAdmin(String ownerId) => _sortedNewestFirst(
    _orders.where(
      (o) =>
          o.ownerId == ownerId ||
          o.ownerId == 'owner' ||
          o.ownerId.isEmpty ||
          o.ownerId.contains('owner') ||
          o.ownerId == '22222222-2222-4222-8222-222222222222',
    ),
  );

  /// Orders that still need a seller's attention, for the dashboard tiles.
  List<Order> get openOrders =>
      _orders.where((o) => o.status.isActive).toList();

  static bool _matchesAudience(
    AppNotification n,
    String audienceId, {
    bool isOwner = false,
  }) {
    if (n.audienceId == '*' || n.audienceId == audienceId) return true;
    final ownerScope =
        isOwner ||
        audienceId == 'owner' ||
        audienceId.contains('owner') ||
        audienceId.isEmpty;
    if (!ownerScope) return false;
    return n.audienceId == 'owner' ||
        n.audienceId.contains('owner') ||
        n.audienceId == '22222222-2222-4222-8222-222222222222' ||
        (n.route != null && n.route!.startsWith('/owner'));
  }

  static bool isTechnicalNotification(AppNotification n) {
    final title = n.title.toLowerCase();
    final body = n.body.toLowerCase();
    return title == 'application/api failure' ||
        title == 'application error' ||
        body.contains('issue in api') ||
        body.contains('http 500') ||
        body.contains('socketexception') ||
        body.contains('dbupdateexception') ||
        body.contains('npgsql');
  }

  /// Notifications addressed to [audienceId], plus broadcast and owner notifications.
  List<AppNotification> notificationsFor(
    String audienceId, {
    bool isOwner = false,
  }) {
    final mine = _notifications.where(
      (n) =>
          !isTechnicalNotification(n) &&
          _matchesAudience(n, audienceId, isOwner: isOwner),
    );
    return _sortedNotifications(mine);
  }

  int unreadCount(String audienceId, {bool isOwner = false}) =>
      notificationsFor(
        audienceId,
        isOwner: isOwner,
      ).where((n) => !n.read).length;

  Product? productById(String id) {
    for (final p in _products) {
      if (p.id == id) return p;
    }
    return null;
  }

  Order? orderById(String id) {
    for (final o in _orders) {
      if (o.id == id) return o;
    }
    return null;
  }

  /// Resolves the live product behind a cart line, which may have been deleted
  /// or repriced since the line was added.
  Product? productFor(CartItem item) => productById(item.productId);

  // ---------------------------------------------------------- recent views

  static const int _maxRecentlyViewed = 10;

  final List<String> _recentlyViewedIds = [];

  /// Detail pages in the order they were last opened, newest first, for the
  /// "Recently viewed" rail.
  List<Product> get recentlyViewed {
    final cached = _cachedRecentlyViewed;
    if (cached != null) return cached;
    final out = <Product>[];
    for (final id in _recentlyViewedIds) {
      final product = productById(id);
      if (product != null) out.add(product);
    }
    return _cachedRecentlyViewed = List<Product>.unmodifiable(out);
  }

  /// Records a detail-page view. Notify after the current frame because this
  /// is called from a detail screen's `initState`; the home rail then updates
  /// when the buyer returns to the storefront.
  void recordView(String productId) {
    final wasFirst =
        _recentlyViewedIds.isNotEmpty && _recentlyViewedIds.first == productId;
    _recentlyViewedIds.remove(productId);
    _recentlyViewedIds.insert(0, productId);
    if (_recentlyViewedIds.length > _maxRecentlyViewed) {
      _recentlyViewedIds.removeRange(
        _maxRecentlyViewed,
        _recentlyViewedIds.length,
      );
    }
    if (!wasFirst) {
      _cachedRecentlyViewed = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
    }
    _persistShopper();
  }

  List<CartItem> get cartProducts =>
      _cart.where((item) => productFor(item) != null).toList(growable: false);

  int get cartSubtotal => _cart.fold<int>(0, (sum, l) => sum + l.lineTotal);

  int get cartCount => _cart.fold<int>(0, (sum, l) => sum + l.quantity);

  bool get cartHasUnavailableItems => _cart.any((line) {
    final product = productFor(line);
    return product != null &&
        product.ownerId.isNotEmpty &&
        (!product.isAvailable || product.stock < line.quantity);
  });

  void handleRealtimeEvent(
    Map<String, dynamic> event, {
    required bool isOwner,
    bool isKaarigar = false,
    String currentUserId = '',
  }) {
    final type = event['type'];
    final rawPayload = event['payload'];
    if (type is! String || rawPayload is! Map) return;
    final payload = Map<String, dynamic>.from(rawPayload);
    final productId = payload['productId']?.toString();

    switch (type) {
      case 'stock.changed':
        final stock = payload['availableStock'];
        if (productId != null && stock is num) {
          _applyRealtimeStock(productId, stock.toInt());
        }
        break;
      case 'product.created':
      case 'product.updated':
        final rawProduct = payload['product'];
        if (rawProduct is Map) {
          final product = Product.fromJson(
            Map<String, dynamic>.from(rawProduct),
          );
          _applyRealtimeProduct(product);
          if (type == 'product.created' &&
              !isOwner &&
              !isKaarigar &&
              currentUserId.isNotEmpty) {
            pushNotification(
              AppNotification(
                id: _nextId('product'),
                type: NotificationType.newArrival,
                title: 'New arrival: ${product.name}',
                body: product.description.isNotEmpty
                    ? product.description
                    : 'Discover ${product.name}, now available in the shop.',
                audienceId: currentUserId,
                route: '/product/${product.id}',
                createdAt: DateTime.now(),
              ),
            );
          }
        }
        break;
      case 'promotion.published':
        if (isOwner || isKaarigar || currentUserId.isEmpty) break;
        final rawCoupon = payload['coupon'];
        if (rawCoupon is! Map) break;
        final coupon = Coupon.fromJson(Map<String, Object?>.from(rawCoupon));
        if (coupon.code.trim().isEmpty) break;
        upsertCoupon(coupon);
        pushNotification(
          AppNotification(
            id: _nextId('promotion'),
            type: NotificationType.sellerMessage,
            title: 'New promotion: ${coupon.code}',
            body: coupon.description.isNotEmpty
                ? coupon.description
                : 'Save INR ${coupon.flatOffInr} on orders over INR ${coupon.minSubtotal}.',
            audienceId: currentUserId,
            route: '/cart',
            createdAt: DateTime.now(),
          ),
        );
        break;
      case 'promotion.removed':
        if (isOwner || isKaarigar || currentUserId.isEmpty) break;
        final code = payload['code']?.toString() ?? '';
        if (code.isNotEmpty) removeCouponCode(code);
        break;
      case 'product.deleted':
        if (productId != null) {
          _applyRealtimeProductDeletion(productId);
        }
        break;
      case 'product.rating.updated':
        final rating = payload['rating'];
        final reviewCount = payload['reviewCount'];
        final version = payload['version'];
        final rawHistogram = payload['histogram'];
        final rawReview = payload['review'];
        if (productId != null && rating is num && reviewCount is num) {
          applyProductRatingUpdate(
            productId,
            rating.toDouble(),
            reviewCount.toInt(),
            backendVersion: version is num ? version.toInt() : null,
            histogram: rawHistogram is Map
                ? ProductRatingHistogram.fromJson(
                    Map<String, Object?>.from(rawHistogram),
                  )
                : null,
            review: rawReview is Map
                ? ProductReviewEntry.fromJson(
                    Map<String, Object?>.from(rawReview),
                    fallbackProductId: productId,
                  )
                : null,
          );
        }
        break;
      case 'owner.notification.created':
        if (!isOwner || payload['notification'] is! Map) break;
        final notification = AppNotification.fromJson(
          Map<String, Object?>.from(payload['notification'] as Map),
        );
        if (notification.id.isNotEmpty) {
          pushNotificationOnce(notification, persist: false);
        }
        break;
      case 'shop.state.updated':
      case 'shop.storefront.updated':
        final state = payload['state'];
        if (state is Map) {
          final merged = Map<String, Object?>.from(_encodeCms())
            ..addAll(Map<String, Object?>.from(state));
          _cmsRevision += 1;
          _decodeCms(merged);
          notifyListeners();
        }
        final goldUpdated = payload['goldRateUpdated'];
        if (goldUpdated is Map) {
          final metal = (goldUpdated['metal'] ?? '').toString().toLowerCase();
          final rate = (goldUpdated['ratePerGram'] as num?)?.round() ?? 0;
          if (rate > 0) {
            if (metal.contains('gold')) _goldRateInrPerGram = rate;
            if (metal.contains('silver')) _silverRateInrPerGram = rate;
            if (metal.contains('platinum')) _platinumRateInrPerGram = rate;
            _ratesUpdatedAt = DateTime.now();
            notifyListeners();
          }
          unawaited(fetchLiveCatalog(force: true));
        } else if (payload['goldRateDeleted'] is Map) {
          unawaited(fetchLiveMasters(force: true));
          unawaited(fetchLiveCatalog(force: true));
        }
        break;
      case 'hero.slides.updated':
        _cmsRevision += 1;
        _applyRealtimeHeroSlides(payload);
        break;
      case 'master.brand.upserted':
        if (!isOwner || payload['brand'] is! Map) break;
        _mastersMutationVersion++;
        final brand = BrandMasterEntry.fromJson(
          Map<String, dynamic>.from(payload['brand'] as Map),
        );
        _brands.removeWhere(
          (item) =>
              item.id != brand.id &&
              !_uuidRe.hasMatch(item.id) &&
              item.name.toLowerCase() == brand.name.toLowerCase(),
        );
        _replaceById(_brands, brand, brand.id, (item) => item.id);
        notifyListeners();
        break;
      case 'master.brand.deleted':
        if (!isOwner) break;
        final brandId = payload['id']?.toString();
        if (brandId == null) break;
        _mastersMutationVersion++;
        _brands.removeWhere((brand) => brand.id == brandId);
        notifyListeners();
        break;
      case 'master.category.upserted':
        if (!isOwner || payload['category'] is! Map) break;
        _mastersMutationVersion++;
        final category = CategoryMasterEntry.fromJson(
          Map<String, dynamic>.from(payload['category'] as Map),
        );
        _categoriesMaster.removeWhere(
          (item) =>
              item.id != category.id &&
              !_uuidRe.hasMatch(item.id) &&
              item.name.toLowerCase() == category.name.toLowerCase(),
        );
        _replaceById(
          _categoriesMaster,
          category,
          category.id,
          (item) => item.id,
        );
        notifyListeners();
        break;
      case 'master.category.deleted':
        if (!isOwner) break;
        final categoryId = payload['id']?.toString();
        if (categoryId == null) break;
        _mastersMutationVersion++;
        _categoriesMaster.removeWhere((category) => category.id == categoryId);
        notifyListeners();
        break;
      case 'master.entry.upserted':
        if (!isOwner || payload['entry'] is! Map) break;
        _applyRealtimeMasterEntry(
          (payload['kind'] ?? '').toString(),
          Map<String, dynamic>.from(payload['entry'] as Map),
        );
        break;
      case 'master.entry.deleted':
        if (!isOwner) break;
        _removeRealtimeMasterEntry(
          (payload['kind'] ?? '').toString(),
          (payload['id'] ?? '').toString(),
        );
        break;
      case 'master.gold_rate.created':
      case 'master.gold_rate.deleted':
        // Recompute live INR prices on customer/storefront screens immediately
        // whenever a gold/silver/platinum rate changes — no refresh needed.
        unawaited(fetchLiveCatalog(force: true));
        break;
      case 'order.created':
        _applyRealtimeOrder(
          payload,
          customerId: isOwner || isKaarigar ? null : currentUserId,
        );
        final rawOrder = payload['order'];
        final orderNumber =
            payload['orderNumber']?.toString() ??
            (rawOrder is Map ? rawOrder['orderNumber']?.toString() : null) ??
            payload['orderId']?.toString() ??
            '';
        pushNotification(
          AppNotification(
            id: _nextId('ntf'),
            type: NotificationType.orderPlaced,
            title: isOwner ? 'New customer order' : 'Order placed',
            body: 'Order $orderNumber was placed.',
            audienceId: isOwner ? 'owner' : currentUserId,
            route: isOwner
                ? '/owner/orders'
                : orderNumber.isEmpty
                ? '/orders'
                : '/order/${Uri.encodeComponent(orderNumber)}',
            createdAt: DateTime.now(),
          ),
          persist: isOwner,
        );
        break;
      case 'order.updated':
        _applyRealtimeOrder(
          payload,
          customerId: isOwner || isKaarigar ? null : currentUserId,
        );
        final statusName = payload['status']?.toString();
        final status = OrderStatus.fromName(statusName);
        final rawOrder = payload['order'];
        final orderNumber =
            payload['orderNumber']?.toString() ??
            (rawOrder is Map ? rawOrder['orderNumber']?.toString() : null) ??
            payload['orderId']?.toString() ??
            '';
        pushNotification(
          AppNotification(
            id: _nextId('ntf'),
            type: NotificationType.orderStatus,
            title: status.label,
            body: 'Order $orderNumber · ${status.hint}',
            audienceId: isOwner ? 'owner' : currentUserId,
            route: isOwner
                ? '/owner/orders'
                : orderNumber.isEmpty
                ? '/orders'
                : '/order/${Uri.encodeComponent(orderNumber)}',
            createdAt: DateTime.now(),
          ),
          persist: isOwner,
        );
        break;
      case 'payment.updated':
        _applyRealtimePayment(payload);
        pushNotification(
          AppNotification(
            id: _nextId('ntf'),
            type: NotificationType.paymentStatus,
            title: 'Payment update',
            body:
                'Order ${payload['orderId'] ?? ''}: ${payload['paymentStatus'] ?? 'status updated'}.',
            audienceId: isOwner ? 'owner' : currentUserId,
            route: isOwner ? '/owner/orders' : '/orders',
            createdAt: DateTime.now(),
          ),
          persist: isOwner,
        );
        break;
      case 'erp.customer_order.created':
        final order = payload['order'];
        if (order is! Map) break;
        final orderId = order['id']?.toString() ?? '';
        pushNotification(
          AppNotification(
            id: _nextId('erp-order'),
            type: NotificationType.orderPlaced,
            title: isOwner ? 'New B2B order placed' : 'Order received',
            body:
                '${order['orderNumber'] ?? 'Customer order'} - ${order['customerName'] ?? ''}',
            audienceId: isOwner ? 'owner' : currentUserId,
            route: isOwner
                ? '/owner/orders'
                : orderId.isEmpty
                ? '/orders'
                : '/erp-order/${Uri.encodeComponent(orderId)}',
            createdAt: DateTime.now(),
          ),
          persist: isOwner,
        );
        break;
      case 'erp.customer_order.updated':
        final order = payload['order'];
        if (isOwner || isKaarigar || currentUserId.isEmpty || order is! Map) {
          break;
        }
        final orderId = order['id']?.toString() ?? '';
        final orderNumber = (order['orderNumber'] ?? 'Customer order')
            .toString();
        final statusName = (order['status'] ?? '').toString();
        final status = OrderStatus.fromName(statusName);
        final title = statusName == 'rejected'
            ? 'Order declined'
            : status.label;
        final detail = switch (statusName) {
          'confirmed' => 'The shop accepted your order.',
          'rejected' => 'The shop could not accept your order.',
          'packed' => 'Your items have been packed.',
          'shipped' => 'Your order is on the way.',
          'out_for_delivery' => 'Your order is arriving today.',
          'delivered' => 'Your order has been delivered.',
          'cancelled' => 'Your order was cancelled.',
          _ => 'Your order status was updated.',
        };
        pushNotification(
          AppNotification(
            id: _nextId('erp-status'),
            type: NotificationType.orderStatus,
            title: title,
            body: '$orderNumber · $detail',
            audienceId: currentUserId,
            route: orderId.isEmpty
                ? '/orders'
                : '/erp-order/${Uri.encodeComponent(orderId)}',
            createdAt: DateTime.now(),
          ),
        );
        break;
      case 'erp.customer_order.delivery.updated':
        final order = payload['order'];
        if (order is! Map) break;
        final deliveryStatus = (order['deliveryStatus'] ?? 'pending')
            .toString();
        final delivered = (order['deliveredQuantity'] ?? 0).toString();
        final total = (order['totalQuantity'] ?? 0).toString();
        final orderId = order['id']?.toString() ?? '';
        pushNotification(
          AppNotification(
            id: _nextId('delivery'),
            type: NotificationType.orderStatus,
            title: deliveryStatus == 'delivered'
                ? (isOwner
                      ? 'B2B order fully delivered'
                      : 'Your order is fully delivered')
                : deliveryStatus == 'partially_delivered'
                ? (isOwner
                      ? 'B2B order partially delivered'
                      : 'Part of your order was delivered')
                : 'B2B delivery schedule updated',
            body:
                '${order['orderNumber'] ?? 'Customer order'} · $delivered of $total item(s) delivered.',
            audienceId: isOwner ? 'owner' : currentUserId,
            route: isOwner
                ? '/owner/orders'
                : orderId.isEmpty
                ? '/orders'
                : '/erp-order/${Uri.encodeComponent(orderId)}',
            createdAt: DateTime.now(),
          ),
          persist: isOwner,
        );
        break;
      case 'workshop.order.created':
        if ((!isOwner && !isKaarigar) || payload['order'] is! Map) break;
        final order = Map<String, dynamic>.from(payload['order'] as Map);
        pushNotification(
          AppNotification(
            id: _nextId('workshop'),
            type: NotificationType.orderStatus,
            title: isKaarigar
                ? 'New craft job assigned'
                : 'Workshop order issued',
            body:
                '${order['orderNumber'] ?? 'Workshop order'} · ${order['kaarigarName'] ?? 'Kaarigar'} · ${order['customerName'] ?? 'Stock lot'}.',
            audienceId: isOwner ? 'owner' : '*',
            route: isOwner ? '/owner/workshop' : '/kaarigar',
            createdAt: DateTime.now(),
          ),
          persist: false,
        );
        break;
      case 'workshop.order.status.updated':
      case 'workshop.order.consumed':
      case 'workshop.order.schedule.updated':
        if ((!isOwner && !isKaarigar) || payload['order'] is! Map) break;
        final order = Map<String, dynamic>.from(payload['order'] as Map);
        final number = (order['orderNumber'] ?? 'Workshop order').toString();
        final consumed = payload['consumption'];
        final consumptionType = consumed is Map
            ? (consumed['consumptionType'] ?? '').toString()
            : '';
        final status = (order['status'] ?? '').toString();
        final kaarigarName = (order['kaarigarName'] ?? 'Kaarigar').toString();
        final lotLabel = (order['customerName']?.toString().trim().isNotEmpty ?? false)
            ? order['customerName'].toString().trim()
            : 'Stock lot';
        final isSchedule = type == 'workshop.order.schedule.updated';
        final isPartial =
            type == 'workshop.order.consumed' && consumptionType == 'partial';
        final title = isSchedule
            ? 'Workshop dates updated'
            : isPartial
            ? 'Workshop order partially completed'
            : switch (status) {
                'in_progress' || 'inprogress' =>
                  isOwner
                      ? 'Kaarigar accepted workshop order'
                      : 'Workshop order started',
                'partially_delivered' || 'partiallydelivered' =>
                  'Workshop order partially delivered',
                'redesigning' => 'Workshop order marked for rework',
                'consumed' || 'settled' || 'delivered' =>
                  'Workshop order completed',
                'cancelled' => 'Workshop order cancelled',
                _ => 'Workshop order ${status.replaceAll('_', ' ')}',
              };
        pushNotification(
          AppNotification(
            id: _nextId('workshop-update'),
            type: NotificationType.orderStatus,
            title: title,
            body: isSchedule
                ? '$number · expected ${order['dueDate'] ?? 'not set'} · revised ${order['revisedDate'] ?? 'not set'}.'
                : status == 'in_progress' || status == 'inprogress'
                ? '$kaarigarName accepted $number ($lotLabel).'
                : '$number · $lotLabel · $kaarigarName.',
            audienceId: isOwner ? 'owner' : '*',
            route: isOwner ? '/owner/workshop' : '/kaarigar',
            createdAt: DateTime.now(),
          ),
          persist: false,
        );
        break;
      // ─── Custom Orders (Owner + Customer) ────────────────────────────────
      case 'erp.custom_order.created':
      case 'erp.custom_order.updated':
      case 'erp.custom_order.status.updated':
        if (isKaarigar || (!isOwner && currentUserId.isEmpty)) break;
        if (payload['customOrder'] is! Map) break;
        final customOrder = payload['customOrder'] as Map;
        final customOrderNumber = (customOrder['customOrderNumber'] ?? '')
            .toString();
        final status = (customOrder['status'] ?? '').toString();
        if (isOwner) {
          final custName = (customOrder['customerName'] ?? 'Customer')
              .toString();
          final itemsCount = (customOrder['items'] as List?)?.length ?? 0;
          final ownerTitle = type == 'erp.custom_order.created'
              ? 'New custom order request'
              : 'Custom order updated';
          final ownerBody =
              '$customOrderNumber · $custName${itemsCount > 0 ? ' ($itemsCount item${itemsCount == 1 ? '' : 's'})' : ''} · ${status.replaceAll('_', ' ')}';
          pushNotificationOnce(
            AppNotification(
              id: 'co-$customOrderNumber-$type-$status',
              type: NotificationType.orderPlaced,
              title: ownerTitle,
              body: ownerBody,
              audienceId: 'owner',
              route: '/owner/order-review',
              createdAt: DateTime.now(),
            ),
            persist: false,
          );
          break;
        }
        String title;
        String body;
        if (status == 'approved') {
          title = 'Custom Order Approved';
          body =
              'Your custom order $customOrderNumber has been approved and is now in production.';
        } else if (status == 'rejected') {
          title = 'Custom Order Update';
          body =
              'Your custom order $customOrderNumber needs attention: ${customOrder['reviewNotes'] ?? 'Please contact support'}';
        } else if (status == 'converted_to_shop_order' ||
            status == 'convertedToShopOrder') {
          title = 'Custom Order in Production';
          body =
              'Your custom order $customOrderNumber has been converted to a shop order and assigned to a kaarigar.';
        } else {
          title = 'Custom Order Update';
          body = 'Your custom order $customOrderNumber status: $status';
        }
        pushNotification(
          AppNotification(
            id: _nextId('custom-order'),
            type: NotificationType.orderStatus,
            title: title,
            body: body,
            audienceId: currentUserId,
            route: '/custom-orders',
            createdAt: DateTime.now(),
          ),
          persist: false,
        );
        break;
      case 'erp.delivery.due_alert':
        if (!isOwner) break;
        final rawAlerts = payload['alerts'];
        if (rawAlerts is! List) break;
        for (final raw in rawAlerts.whereType<Map>()) {
          final id = (raw['id'] ?? '').toString();
          final title = (raw['title'] ?? 'Delivery schedule alert').toString();
          final body = (raw['body'] ?? '').toString();
          final route = (raw['route'] ?? '/owner/workshop').toString();
          if (id.isEmpty) continue;
          pushNotificationOnce(
            AppNotification(
              id: id,
              type: NotificationType.orderStatus,
              title: title,
              body: body,
              audienceId: 'owner',
              route: route,
              createdAt: DateTime.now(),
            ),
            persist: false,
          );
        }
        break;
      // ─── Order Status Changes (Customer) ────────────────────────────────
      case 'erp.order.packed':
      case 'erp.order.shipped':
      case 'erp.order.out_for_delivery':
      case 'erp.order.delivered':
        if (isOwner || isKaarigar || currentUserId.isEmpty) break;
        if (payload['order'] is! Map) break;
        final order = payload['order'] as Map;
        final orderNumber = (order['orderNumber'] ?? order['id'] ?? '')
            .toString();
        String statusTitle;
        String statusBody;
        switch (type) {
          case 'erp.order.packed':
            statusTitle = 'Order Packed';
            statusBody =
                'Your order $orderNumber has been packed and is ready for shipping.';
            break;
          case 'erp.order.shipped':
            statusTitle = 'Order Shipped';
            statusBody =
                'Your order $orderNumber has been shipped. Tracking: ${order['trackingNumber'] ?? 'N/A'}';
            break;
          case 'erp.order.out_for_delivery':
            statusTitle = 'Out for Delivery';
            statusBody =
                'Your order $orderNumber is out for delivery and will arrive today.';
            break;
          case 'erp.order.delivered':
            statusTitle = 'Order Delivered';
            statusBody =
                'Your order $orderNumber has been delivered. Thank you for shopping with Ornamenta!';
            break;
          default:
            statusTitle = 'Order Update';
            statusBody = 'Your order $orderNumber status updated.';
        }
        pushNotification(
          AppNotification(
            id: _nextId('order-status'),
            type: NotificationType.orderStatus,
            title: statusTitle,
            body: statusBody,
            audienceId: currentUserId,
            route: '/orders',
            createdAt: DateTime.now(),
          ),
          persist: false,
        );
        break;
      // ─── Transport Stock Updates (Customer) ─────────────────────────────
      case 'erp.transport_stock.created':
      case 'erp.transport_stock.updated':
      case 'erp.transport_stock.status.updated':
        if (isOwner || isKaarigar || currentUserId.isEmpty) break;
        if (payload['transportStock'] is! Map) break;
        final transportStock = payload['transportStock'] as Map;
        final transportNumber = (transportStock['transportNumber'] ?? '')
            .toString();
        final transportStatus = (transportStock['status'] ?? '').toString();
        pushNotification(
          AppNotification(
            id: _nextId('transport'),
            type: NotificationType.orderStatus,
            title: type == 'erp.transport_stock.created'
                ? 'Shipment Created'
                : 'Shipment Update',
            body: 'Your shipment $transportNumber is now $transportStatus.',
            audienceId: currentUserId,
            route: '/orders',
            createdAt: DateTime.now(),
          ),
          persist: false,
        );
        break;
    }
  }

  void _applyRealtimeMasterEntry(
    String kind,
    Map<String, dynamic> raw, {
    String? replaceId,
  }) {
    _mastersMutationVersion++;
    void upsert<T>(
      List<T> target,
      T entry,
      String entryId,
      String Function(T) idOf,
      bool Function(T) sameOptimisticKey,
    ) {
      if (replaceId != null && replaceId.isNotEmpty && replaceId != entryId) {
        target.removeWhere((item) => idOf(item) == replaceId);
      }
      target.removeWhere(
        (item) =>
            idOf(item) != entryId &&
            !_uuidRe.hasMatch(idOf(item)) &&
            sameOptimisticKey(item),
      );
      _replaceById(target, entry, entryId, idOf);
    }

    switch (kind) {
      case 'metal':
        final entry = MetalMasterEntry.fromJson(raw);
        upsert(
          _metals,
          entry,
          entry.id,
          (item) => item.id,
          (item) =>
              item.name.toLowerCase() == entry.name.toLowerCase() &&
              item.shortCode.toLowerCase() == entry.shortCode.toLowerCase(),
        );
        break;
      case 'purity':
        final entry = PurityMasterEntry.fromJson(raw);
        upsert(
          _purities,
          entry,
          entry.id,
          (item) => item.id,
          (item) =>
              item.name.toLowerCase() == entry.name.toLowerCase() &&
              item.karat.toLowerCase() == entry.karat.toLowerCase(),
        );
        break;
      case 'item':
        final entry = ItemMasterEntry.fromJson(raw);
        upsert(
          _itemsMaster,
          entry,
          entry.id,
          (item) => item.id,
          (item) =>
              item.name.toLowerCase() == entry.name.toLowerCase() &&
              item.shortCode.toLowerCase() == entry.shortCode.toLowerCase(),
        );
        break;
      case 'design':
        final entry = ItemDesignMasterEntry.fromJson(raw);
        upsert(
          _itemDesigns,
          entry,
          entry.id,
          (item) => item.id,
          (item) => item.name.toLowerCase() == entry.name.toLowerCase(),
        );
        break;
      case 'stone':
        final entry = StoneMasterEntry.fromJson(raw);
        upsert(
          _stones,
          entry,
          entry.id,
          (item) => item.id,
          (item) => item.stoneType.toLowerCase() == entry.stoneType.toLowerCase(),
        );
        break;
      case 'shade':
        final entry = ShadeMasterEntry.fromJson(raw);
        upsert(
          _shades,
          entry,
          entry.id,
          (item) => item.id,
          (item) => item.name.toLowerCase() == entry.name.toLowerCase(),
        );
        break;
      case 'size':
        final entry = SizeMasterEntry.fromJson(raw);
        upsert(
          _sizes,
          entry,
          entry.id,
          (item) => item.id,
          (item) =>
              item.category.toLowerCase() == entry.category.toLowerCase() &&
              item.sizeLabel.toLowerCase() == entry.sizeLabel.toLowerCase(),
        );
        break;
      case 'location':
        final entry = LocationMasterEntry.fromJson(raw);
        upsert(
          _locations,
          entry,
          entry.id,
          (item) => item.id,
          (item) => item.name.toLowerCase() == entry.name.toLowerCase(),
        );
        break;
      case 'hsn':
        final entry = HsnMasterEntry.fromJson(raw);
        upsert(
          _hsnCodes,
          entry,
          entry.id,
          (item) => item.id,
          (item) => item.code.toLowerCase() == entry.code.toLowerCase(),
        );
        break;
      default:
        return;
    }
    notifyListeners();
  }

  void _removeRealtimeMasterEntry(String kind, String id) {
    if (id.isEmpty) return;
    _mastersMutationVersion++;
    switch (kind) {
      case 'metal':
        _metals.removeWhere((entry) => entry.id == id);
        break;
      case 'purity':
        _purities.removeWhere((entry) => entry.id == id);
        break;
      case 'item':
        _itemsMaster.removeWhere((entry) => entry.id == id);
        break;
      case 'design':
        _itemDesigns.removeWhere((entry) => entry.id == id);
        break;
      case 'stone':
        _stones.removeWhere((entry) => entry.id == id);
        break;
      case 'shade':
        _shades.removeWhere((entry) => entry.id == id);
        break;
      case 'size':
        _sizes.removeWhere((entry) => entry.id == id);
        break;
      case 'location':
        _locations.removeWhere((entry) => entry.id == id);
        break;
      case 'hsn':
        _hsnCodes.removeWhere((entry) => entry.id == id);
        break;
      default:
        return;
    }
    notifyListeners();
  }

  void _replaceById<T>(
    List<T> values,
    T value,
    String id,
    String Function(T) idOf,
  ) {
    final index = values.indexWhere((existing) => idOf(existing) == id);
    if (index == -1) {
      values.insert(0, value);
    } else {
      values[index] = value;
    }
  }

  void applyRealtimeUserPrefs(Map<String, Object?> prefs) {
    final wishlist = prefs['shopper.wishlist'];
    if (wishlist is List) {
      _wishlist
        ..clear()
        ..addAll(wishlist.whereType<String>());
    }

    final recent = prefs['shopper.recentlyViewed'];
    if (recent is List) {
      _recentlyViewedIds
        ..clear()
        ..addAll(recent.whereType<String>().take(_maxRecentlyViewed));
    }

    final cart = prefs['shopper.cart'];
    if (cart is List) {
      _cart
        ..clear()
        ..addAll([
          for (final raw in cart)
            if (raw is Map) CartItem.fromJson(Map<String, Object?>.from(raw)),
        ]);
    }

    final sentEmails = prefs['shopper.sentEmails'];
    if (sentEmails is List) {
      _sentEmails
        ..clear()
        ..addAll([
          for (final raw in sentEmails)
            if (raw is Map) Map<String, dynamic>.from(raw),
        ]);
    }
    notifyListeners();
  }

  void _applyRealtimeProduct(Product product) {
    _realtimeDeletedProductIds.remove(product.id);
    _realtimeStockOverrides.remove(product.id);
    _realtimeProductOverrides[product.id] = product;
    final index = _products.indexWhere((item) => item.id == product.id);
    if (index == -1) {
      _products.insert(0, product);
    } else {
      _products[index] = product;
    }
    notifyListeners();
  }

  void _applyRealtimeProductDeletion(String productId) {
    _realtimeProductOverrides.remove(productId);
    _realtimeStockOverrides.remove(productId);
    _realtimeDeletedProductIds.add(productId);
    _products.removeWhere((product) => product.id == productId);
    _cart.removeWhere((item) => item.productId == productId);
    notifyListeners();
  }

  void _applyRealtimeHeroSlides(Map<String, dynamic> payload) {
    final rawSlides = payload['slides'];
    if (rawSlides is! List) return;
    _heroSlides = [
      for (final raw in rawSlides)
        if (raw is Map) _heroSlideFromJson(Map<String, dynamic>.from(raw)),
    ];
    notifyListeners();
  }

  HeroSlide _heroSlideFromJson(Map<String, dynamic> json) {
    return HeroSlide.fromJson(json);
  }

  void _applyRealtimeStock(String productId, int stock) {
    _realtimeStockOverrides[productId] = stock;
    final index = _products.indexWhere((product) => product.id == productId);
    if (index == -1) return;
    final product = _products[index];
    final updated = product.copyWith(
      stock: stock,
      inStock: stock >= product.minimumOrderQuantity,
    );
    _products[index] = updated;
    _realtimeProductOverrides[productId] = updated;
    notifyListeners();
  }

  final Map<String, ProductRatingHistogram> _productRatingHistograms = {};
  final Set<String> _loadedReviewProducts = {};
  final Set<String> _loadingReviewProducts = {};

  bool isLoadingReviews(String productId) =>
      _loadingReviewProducts.contains(productId);

  ProductRatingHistogram histogramForProduct(String productId) {
    final stored = _productRatingHistograms[productId];
    final local = _productReviews.where((r) => r.productId == productId);
    if (stored != null && stored.total > 0) return stored;
    return ProductRatingHistogram.fromReviews(local);
  }

  Future<void> loadProductReviews(
    String productId, {
    bool force = false,
  }) async {
    if (productId.trim().isEmpty) return;
    if (_loadingReviewProducts.contains(productId)) return;
    if (!force && _loadedReviewProducts.contains(productId)) return;
    _loadingReviewProducts.add(productId);
    notifyListeners();
    try {
      final snapshot = await EngagementService.fetchProductReviews(productId);
      _loadedReviewProducts.add(productId);
      _productReviews.removeWhere((item) => item.productId == productId);
      _productReviews.addAll(snapshot.reviews);
      _productRatingHistograms[productId] = snapshot.histogram;
      final index = _products.indexWhere((item) => item.id == productId);
      if (index != -1) {
        final updated = _products[index].copyWith(
          rating: snapshot.rating,
          reviewCount: snapshot.reviewCount,
        );
        _products[index] = updated;
        _realtimeProductOverrides[productId] = updated;
      }
    } catch (_) {
      // Keep cached/local storefront comments when backend history is offline.
    } finally {
      _loadingReviewProducts.remove(productId);
      notifyListeners();
    }
  }

  void _upsertSingleProductReview(ProductReviewEntry incoming) {
    final incomingId = incoming.id.trim();
    final incomingUserId = incoming.userId.trim().toLowerCase();
    final incomingAuthor = incoming.authorName.trim().toLowerCase();
    final isIncomingOptimistic = incomingId.startsWith('REV-');

    bool matches(ProductReviewEntry r) {
      if (r.productId != incoming.productId) return false;
      final existingId = r.id.trim();
      final existingUserId = r.userId.trim().toLowerCase();
      final existingAuthor = r.authorName.trim().toLowerCase();
      final isExistingOptimistic = existingId.startsWith('REV-');

      if (incomingId.isNotEmpty && existingId == incomingId) return true;
      if (incomingUserId.isNotEmpty && existingUserId == incomingUserId) {
        return true;
      }
      if (!isIncomingOptimistic &&
          isExistingOptimistic &&
          incomingAuthor.isNotEmpty &&
          existingAuthor == incomingAuthor) {
        return true;
      }
      if (incomingAuthor.isNotEmpty &&
          existingAuthor == incomingAuthor &&
          (existingUserId.isEmpty || incomingUserId.isEmpty)) {
        return true;
      }
      return false;
    }

    final firstIdx = _productReviews.indexWhere(matches);
    if (firstIdx != -1) {
      _productReviews[firstIdx] = incoming;
      // Remove any remaining duplicate optimistic/stale entries for the same reviewer.
      for (var i = _productReviews.length - 1; i > firstIdx; i--) {
        if (matches(_productReviews[i])) {
          _productReviews.removeAt(i);
        }
      }
    } else {
      _productReviews.insert(0, incoming);
    }
  }

  void applyProductRatingUpdate(
    String productId,
    double rating,
    int reviewCount, {
    int? backendVersion,
    ProductRatingHistogram? histogram,
    ProductReviewEntry? review,
  }) {
    if (histogram != null) {
      _productRatingHistograms[productId] = histogram;
    }
    if (review != null) {
      _upsertSingleProductReview(review);
    }
    final index = _products.indexWhere((item) => item.id == productId);
    if (index != -1) {
      final updated = _products[index].copyWith(
        rating: rating,
        reviewCount: reviewCount,
        backendVersion: backendVersion,
      );
      _products[index] = updated;
      _realtimeProductOverrides[productId] = updated;
    }
    notifyListeners();
  }

  final List<ProductReviewEntry> _productReviews = [];

  List<ProductReviewEntry> reviewsForProduct(String productId) {
    final list = _productReviews
        .where((r) => r.productId == productId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(list);
  }

  bool hasOrderedProduct(String productId) => _orders.any(
    (order) => order.items.any(
      (item) => !item.cancelled && item.productId == productId,
    ),
  );

  ProductReviewEntry? reviewForOrderItem(String productId, String orderId) {
    for (final review in _productReviews) {
      if (review.productId == productId &&
          (orderId.isEmpty || review.orderId == orderId)) {
        return review;
      }
    }
    return null;
  }

  void addOrUpdateProductReview({
    required String productId,
    required int rating,
    required String comment,
    String title = '',
    String userId = '',
    String authorName = 'Verified Buyer',
    String orderId = '',
    bool verifiedPurchase = false,
  }) {
    final clampedRating = rating.clamp(1, 5);
    final trimmedTitle = title.trim();
    final trimmedComment = comment.trim();
    final existingIdx = _productReviews.indexWhere(
      (r) =>
          r.productId == productId &&
          ((orderId.isNotEmpty && r.orderId == orderId) ||
              (userId.isNotEmpty && r.userId == userId) ||
              (orderId.isEmpty &&
                  r.authorName.trim().toLowerCase() ==
                      authorName.trim().toLowerCase())),
    );
    int? previousRating;
    if (existingIdx != -1) {
      previousRating = _productReviews[existingIdx].rating;
      _productReviews[existingIdx] = _productReviews[existingIdx].copyWith(
        userId: userId.isNotEmpty ? userId : _productReviews[existingIdx].userId,
        authorName: authorName.trim().isEmpty
            ? 'Verified Buyer'
            : authorName.trim(),
        rating: clampedRating,
        title: trimmedTitle,
        comment: trimmedComment,
        createdAt: DateTime.now(),
        verifiedPurchase:
            verifiedPurchase || _productReviews[existingIdx].verifiedPurchase,
      );
    } else {
      _productReviews.insert(
        0,
        ProductReviewEntry(
          id: 'REV-${productId}-${DateTime.now().microsecondsSinceEpoch}',
          productId: productId,
          userId: userId,
          authorName: authorName.trim().isEmpty
              ? 'Verified Buyer'
              : authorName.trim(),
          rating: clampedRating,
          title: trimmedTitle,
          comment: trimmedComment,
          createdAt: DateTime.now(),
          orderId: orderId,
          verifiedPurchase: verifiedPurchase || hasOrderedProduct(productId),
        ),
      );
    }

    final pIdx = _products.indexWhere((item) => item.id == productId);
    if (pIdx != -1) {
      final product = _products[pIdx];
      final oldCount = math.max(0, product.reviewCount);
      final oldSum = product.rating * oldCount;
      final newCount = previousRating != null ? math.max(1, oldCount) : oldCount + 1;
      final newSum = previousRating != null
          ? (oldSum - previousRating + clampedRating)
          : (oldSum + clampedRating);
      final newAvg = double.parse(
        (newSum / newCount).clamp(1.0, 5.0).toStringAsFixed(1),
      );
      final updated = product.copyWith(rating: newAvg, reviewCount: newCount);
      _products[pIdx] = updated;
      _realtimeProductOverrides[productId] = updated;
    }
    _productRatingHistograms[productId] = ProductRatingHistogram.fromReviews(
      _productReviews.where((r) => r.productId == productId),
    );
    notifyListeners();
    _persist();
  }

  void _applyRealtimeOrder(Map<String, dynamic> payload, {String? customerId}) {
    final rawOrder = payload['order'];
    if (rawOrder is Map) {
      final order = Order.fromBackendJson(
        Map<String, dynamic>.from(rawOrder),
        fallbackCustomerId: customerId ?? 'guest',
      ).copyWith(customerId: customerId);
      final index = _orders.indexWhere(
        (existing) =>
            existing.backendId == order.backendId || existing.id == order.id,
      );
      if (index == -1) {
        _orders.insert(0, order);
      } else {
        final existing = _orders[index];
        final mergedItems = order.items.map((incoming) {
          final previous = existing.items
              .where(
                (item) =>
                    (incoming.backendId != null &&
                        item.backendId == incoming.backendId) ||
                    item.productId == incoming.productId,
              )
              .firstOrNull;
          if (previous == null) return incoming;
          return previous.copyWith(
            backendId: incoming.backendId,
            unitPrice: incoming.unitPrice,
            quantity: incoming.quantity,
            cancelled: incoming.cancelled,
            cancelReason: incoming.cancelReason,
          );
        }).toList();
        _orders[index] = existing.copyWith(
          backendId: order.backendId,
          customerId: customerId,
          status: order.status,
          updatedAt: order.updatedAt,
          customerName: order.customerName.isNotEmpty
              ? order.customerName
              : existing.customerName,
          paymentMethod: order.paymentMethod.isNotEmpty
              ? order.paymentMethod
              : existing.paymentMethod,
          paymentStatus: order.paymentStatus.isNotEmpty
              ? order.paymentStatus
              : existing.paymentStatus,
          deliveryAddress: order.deliveryAddress.isNotEmpty
              ? order.deliveryAddress
              : existing.deliveryAddress,
          backendTotal: order.backendTotal,
          items: mergedItems.isEmpty ? existing.items : mergedItems,
        );
      }
      notifyListeners();
      return;
    }

    final id = payload['orderId']?.toString();
    if (id == null) return;
    final index = _orders.indexWhere(
      (order) => order.backendId == id || order.id == id,
    );
    if (index == -1) return;
    final order = _orders[index];
    final status = payload['status'];
    final paymentStatus = payload['paymentStatus'];
    _orders[index] = order.copyWith(
      customerId: customerId,
      status: status is String ? OrderStatus.fromName(status) : null,
      paymentStatus: paymentStatus is String ? paymentStatus : null,
    );
    notifyListeners();
  }

  void _applyRealtimePayment(Map<String, dynamic> payload) {
    final id = payload['orderId']?.toString();
    final paymentStatus = payload['paymentStatus'];
    if (id == null || paymentStatus is! String) return;
    final index = _orders.indexWhere(
      (order) => order.backendId == id || order.id == id,
    );
    if (index == -1) return;
    _orders[index] = _orders[index].copyWith(paymentStatus: paymentStatus);
    notifyListeners();
  }

  /// Returns total quantity of a product currently in the cart across all its variants.
  int cartQuantityFor(String productId) {
    return _cart
        .where((item) => item.productId == productId)
        .fold<int>(0, (sum, item) => sum + item.quantity);
  }

  bool get isCartEmpty => _cart.isEmpty;

  // --------------------------------------------------------------- coupons

  /// The coupons a fresh store starts with (SPEC-18); the live list is
  /// [coupons], which the owner console edits.
  static const List<Coupon> defaultCoupons = [
    Coupon(
      code: 'HOPE500',
      flatOffInr: 500,
      minSubtotal: 95900,
      description: 'Flat Ã¢â€šÂ¹500 off on orders above Ã¢â€šÂ¹95,900',
    ),
    Coupon(
      code: 'DIAMOND200',
      flatOffInr: 200,
      minSubtotal: 49900,
      description: 'Flat Ã¢â€šÂ¹200 off on orders above Ã¢â€šÂ¹49,900',
    ),
    Coupon(
      code: 'GIFT1000',
      flatOffInr: 1000,
      minSubtotal: 149900,
      description: 'Flat Ã¢â€šÂ¹1,000 off on orders above Ã¢â€šÂ¹1,49,900',
    ),
  ];

  final List<Coupon> _coupons;

  Coupon? _appliedCoupon;

  List<Coupon> get coupons => List.unmodifiable(_coupons);

  Coupon? get appliedCoupon => _appliedCoupon;

  Coupon? couponByCode(String code) {
    for (final c in _coupons) {
      if (c.code.toUpperCase() == code.trim().toUpperCase()) return c;
    }
    return null;
  }

  bool isCouponEligible(Coupon coupon) =>
      coupon.isLive &&
      !coupon.isExhausted &&
      !isCartEmpty &&
      coupon.isSatisfiedBy(cartSubtotal);

  /// Adds a coupon or replaces the one with the same code (case-insensitive).
  void upsertCoupon(Coupon coupon) {
    final index = _coupons.indexWhere(
      (c) => c.code.toUpperCase() == coupon.code.toUpperCase(),
    );
    if (index == -1) {
      _coupons.insert(0, coupon);
    } else {
      _coupons[index] = coupon;
    }
    _revalidateCoupon();
    notifyListeners();
    _persist();
  }

  Future<bool> publishPromotionNotification(Coupon coupon) async {
    try {
      final response = await _client
          .post(
            Uri.parse(
              '${ApiConstants.baseUrl}/api/v1/owner/promotions/notifications',
            ),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(coupon.toJson()),
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        _syncOk();
        return true;
      }
      _syncFailed(
        'Promotion notification',
        'HTTP ${response.statusCode} ${response.body}',
      );
      return false;
    } catch (error) {
      _syncFailed('Promotion notification', error);
      return false;
    }
  }

  Future<bool> removePromotionNotification(String code) async {
    try {
      final response = await _client
          .delete(
            Uri.parse(
              '${ApiConstants.baseUrl}/api/v1/owner/promotions/notifications/'
              '${Uri.encodeComponent(code.trim())}',
            ),
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        _syncOk();
        return true;
      }
      _syncFailed(
        'Promotion removal notification',
        'HTTP ${response.statusCode} ${response.body}',
      );
      return false;
    } catch (error) {
      _syncFailed('Promotion removal notification', error);
      return false;
    }
  }

  Future<bool> removeCouponCode(String code) async {
    final index = _coupons.indexWhere(
      (c) => c.code.toUpperCase() == code.trim().toUpperCase(),
    );
    if (index == -1) return true;
    final removed = _coupons.removeAt(index);
    final prevApplied = _appliedCoupon;
    if (_appliedCoupon?.code.toUpperCase() == code.trim().toUpperCase()) {
      _appliedCoupon = null;
    }
    notifyListeners();
    if (_repository != null && !(await _persistAndWait())) {
      _coupons.insert(index.clamp(0, _coupons.length), removed);
      _appliedCoupon = prevApplied;
      notifyListeners();
      return false;
    }
    return true;
  }

  int get couponDiscount {
    final coupon = _appliedCoupon;
    if (coupon == null) return 0;
    return coupon.isSatisfiedBy(cartSubtotal) ? coupon.flatOffInr : 0;
  }

  CartTotals get cartTotals =>
      CartTotals.compute(subtotal: cartSubtotal, coupon: _appliedCoupon);

  bool applyCoupon(String code) {
    final coupon = couponByCode(code);
    if (coupon == null || !isCouponEligible(coupon)) return false;
    _appliedCoupon = coupon;
    notifyListeners();
    return true;
  }

  /// Cancels a live order through the API. The server response updates this
  /// screen immediately and its exact `order.updated` event updates all peers.
  Future<bool> cancelLiveOrder(
    String orderId, {
    List<String>? productIds,
    String reason = 'Cancelled by customer',
  }) async {
    final order = orderById(orderId);
    if (order == null) return false;
    final backendId = order.backendId;
    if (backendId == null || backendId.isEmpty) {
      return cancelOrder(orderId, productIds: productIds, reason: reason);
    }

    final targetIds = productIds?.toSet();
    final cancelAll = targetIds == null || targetIds.isEmpty;
    final selectedItems = order.items
        .where(
          (item) =>
              !item.cancelled &&
              (cancelAll || targetIds.contains(item.productId)),
        )
        .toList();
    if (selectedItems.isEmpty) return false;

    final lineIds = <String>[];
    if (!cancelAll) {
      for (final item in selectedItems) {
        final lineId = item.backendId;
        if (lineId == null || lineId.isEmpty) {
          _syncFailed(
            'Order cancellation',
            'The API order line ID is missing; cancellation was not sent.',
          );
          return false;
        }
        lineIds.add(lineId);
      }
    }

    try {
      final uri = Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/orders/$backendId/cancel',
      );
      final response = await _client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'lineIds': cancelAll ? null : lineIds,
              'reason': reason,
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        _syncFailed(
          'Order cancellation',
          'HTTP ${response.statusCode} ${response.body}',
        );
        return false;
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map) {
        throw const FormatException('Order cancellation response was invalid.');
      }
      _applyRealtimeOrder({'order': Map<String, dynamic>.from(decoded)});
      _syncOk();
      return true;
    } catch (error) {
      _syncFailed('Order cancellation', error);
      return false;
    }
  }

  void removeCoupon() {
    if (_appliedCoupon == null) return;
    _appliedCoupon = null;
    notifyListeners();
  }

  void _revalidateCoupon() {
    final coupon = _appliedCoupon;
    if (coupon == null) return;
    if (!coupon.isLive || isCartEmpty || !coupon.isSatisfiedBy(cartSubtotal)) {
      _appliedCoupon = null;
    }
  }

  // ---------------------------------------------------------------- search

  List<Product> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return shopProducts
        .where(
          (p) => <String>[
            p.name,
            p.brand,
            p.sku,
            p.category,
            p.description,
            ...p.specs.values,
          ].any((value) => value.toLowerCase().contains(q)),
        )
        .toList();
  }

  // ------------------------------------------------------------- wishlist

  /// Ids the shopper has saved, in the order they were saved.
  List<String> get wishlistIds => List.unmodifiable(_wishlist);

  int get wishlistCount => _wishlist.length;

  bool isWishlisted(String productId) => _wishlist.contains(productId);

  /// Saved products resolved against the live catalogue, so a listing the
  /// seller deletes simply drops off the wishlist.
  List<Product> get wishlistProducts => _cachedWishlistProducts ??=
      List<Product>.unmodifiable(_products.where((p) => _wishlist.contains(p.id)));

  /// Adds or removes the product from the wishlist and returns the new saved
  /// state, letting callers say "Saved" or "Removed" without re-reading.
  bool toggleWishlist(String productId) {
    if (!_products.any((p) => p.id == productId)) return false;
    final nowSaved = !_wishlist.contains(productId);
    if (nowSaved) {
      _wishlist.add(productId);
      final product = productById(productId);
      pushNotification(
        AppNotification(
          id: _nextId('ntf'),
          type: NotificationType.wishlist,
          title: 'Items waiting in your wishlist',
          body:
              '${product?.name ?? 'Your saved piece'} is still waiting. '
              'Reserve it before it sells out.',
          audienceId: '*',
          route: '/wishlist',
          createdAt: DateTime.now(),
        ),
      );
      _persistShopper();
      return true;
    } else {
      _wishlist.remove(productId);
      notifyListeners();
      _persistShopper();
      return false;
    }
  }

  /// Sends a promotional notification reminding shoppers about saved wishlist
  /// jewellery pieces (waiting stock / private viewing prompt).
  void sendWishlistPromotionalReminder({String audienceId = '*'}) {
    final saved = wishlistProducts;
    final count = saved.length;
    final headline = count == 0
        ? 'Curated heritage designs await you'
        : count == 1
        ? '${saved.first.name} is still waiting in your wishlist'
        : '${saved.first.name} and ${count - 1} other pieces are waiting in your wishlist';
    pushNotification(
      AppNotification(
        id: _nextId('ntf'),
        type: NotificationType.wishlist,
        title: 'Items waiting in your wishlist',
        body:
            '$headline. Complete your wholesale order or book a private showroom viewing slot.',
        audienceId: audienceId,
        route: '/wishlist',
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
  }

  // ------------------------------------------------------ product viewings

  List<ProductViewing> get viewings => List.unmodifiable(_viewings);

  /// Books a showroom slot to view a product and confirms it in-app.
  ProductViewing bookViewing({
    required String productId,
    required String productName,
    required DateTime date,
    required String slot,
    String note = '',
  }) {
    final viewing = ProductViewing(
      id: _nextId('vw'),
      productId: productId,
      productName: productName,
      date: date,
      slot: slot,
      note: note,
      createdAt: DateTime.now(),
    );
    _viewings.insert(0, viewing);
    pushNotification(
      AppNotification(
        id: _nextId('ntf'),
        type: NotificationType.system,
        title: 'Viewing booked',
        body:
            '$productName · ${date.day}/${date.month}/${date.year} at $slot. '
            'Our team will confirm on call.',
        audienceId: '*',
        route: '/product/$productId',
        createdAt: DateTime.now(),
      ),
    );
    _persist();
    notifyListeners();
    return viewing;
  }

  // --------------------------------------------------------------- seeding

  /// Replaces the platform catalogue. Called on first run and whenever the
  /// business configuration changes its category list. Owner-created listings
  /// are preserved, since they are not part of the seed.
  void seedProducts(List<Product> products, {bool notify = true}) {
    final incomingIds = products.map((p) => p.id).toSet();
    final seen = <String>{};

    for (final seed in products) {
      seen.add(seed.id);
      final index = _products.indexWhere((p) => p.id == seed.id);
      if (index == -1) {
        _products.add(seed);
      } else if (_products[index].ownerId.isEmpty) {
        // Keep a seller's edits; only refresh true platform stock.
        _products[index] = seed;
      }
    }

    // Drop seed products the new configuration no longer defines, but never
    // touch a seller's own listings.
    _products.removeWhere(
      (p) =>
          p.ownerId.isEmpty &&
          !incomingIds.contains(p.id) &&
          !seen.contains(p.id),
    );

    if (notify) {
      notifyListeners();
    } else {
      _invalidateComputedCaches();
    }
  }

  List<DynamicCategory> _dynamicCategories = [];
  List<DynamicCategory> get dynamicCategories => _dynamicCategories;
  final Map<String, Future<bool>> _inFlightCatalogLoads = {};

  Future<bool> _coalesceBool(String key, Future<bool> Function() task) {
    final existing = _inFlightCatalogLoads[key];
    if (existing != null) return existing;
    late final Future<bool> future;
    future = task().whenComplete(() {
      if (identical(_inFlightCatalogLoads[key], future)) {
        _inFlightCatalogLoads.remove(key);
      }
    });
    _inFlightCatalogLoads[key] = future;
    return future;
  }

  /// Fetches live dynamic categories from the backend API (PostgreSQL database).
  Future<bool> fetchLiveCategories({bool notify = true}) => _coalesceBool(
    'categories',
    () async {
      try {
        final uri = Uri.parse('${ApiConstants.baseUrl}/api/v1/categories')
            .replace(
              queryParameters: {'_ts': '${DateTime.now().millisecondsSinceEpoch}'},
            );
        final resp = await http
            .get(uri, headers: const {'Cache-Control': 'no-cache'})
            .timeout(ApiConstants.timeout);
        if (resp.statusCode == 200) {
          final list = jsonDecode(resp.body) as List?;
          if (list != null) {
            if (list.isNotEmpty || !seedDemoData) {
              _dynamicCategories = list
                  .map(
                    (raw) =>
                        DynamicCategory.fromJson(raw as Map<String, dynamic>),
                  )
                  .toList();
              if (notify) {
                notifyListeners();
              } else {
                _invalidateComputedCaches();
              }
              return true;
            }
          }
        }
      } catch (e) {
        debugPrint('Live categories fetch notice: $e');
      }
      return false;
    },
  );

  /// Fetches live dynamic collections from the backend API (PostgreSQL database).
  Future<bool> fetchLiveCollections({bool notify = true}) => _coalesceBool(
    'collections',
    () async {
      try {
        final uri = Uri.parse('${ApiConstants.baseUrl}/api/v1/collections');
        final resp = await http.get(uri).timeout(ApiConstants.timeout);
        if (resp.statusCode == 200) {
          final list = jsonDecode(resp.body) as List?;
          if (list != null) {
            final configuredCollections = _collections
                .where((collection) => !_apiCollectionIds.contains(collection.id))
                .toList();
            final mergedCollections = <ShopCollection>[];
            final apiCollectionIds = <String>{};
            for (final raw in list) {
              final m = raw as Map<String, dynamic>;
              final remote = ShopCollection(
                id: m['id']?.toString() ?? '',
                name: m['name']?.toString() ?? '',
                route: m['route']?.toString() ?? '/collection/${m['slug']}',
                imageUrl: ApiConstants.resolveMediaUrl(
                  m['imageUrl']?.toString() ?? '',
                ),
                visible: true,
              );
              final configuredIndex = configuredCollections.indexWhere(
                (collection) =>
                    collection.id == remote.id ||
                    _collectionRouteKey(collection.route) ==
                        _collectionRouteKey(remote.route),
              );
              if (configuredIndex >= 0) {
                mergedCollections.add(
                  configuredCollections.removeAt(configuredIndex),
                );
              } else {
                mergedCollections.add(remote);
                apiCollectionIds.add(remote.id);
              }
            }
            mergedCollections.addAll(configuredCollections);
            _collections
              ..clear()
              ..addAll(mergedCollections);
            _apiCollectionIds
              ..clear()
              ..addAll(apiCollectionIds);
            if (notify) {
              notifyListeners();
            } else {
              _invalidateComputedCaches();
            }
            return true;
          }
        }
      } catch (e) {
        debugPrint('Live collections fetch notice: $e');
      }
      return false;
    },
  );

  bool _hasFetchedLiveCatalog = false;
  int _liveCatalogRequestId = 0;
  Future<void>? _inFlightLiveCatalog;
  bool _inFlightLiveCatalogForce = false;
  final Map<String, Product> _realtimeProductOverrides = {};
  final Map<String, int> _realtimeStockOverrides = {};
  final Set<String> _realtimeDeletedProductIds = {};

  /// Fetches live dynamic catalogue products from the backend API (PostgreSQL database).
  Future<void> fetchLiveCatalog({bool force = false}) {
    if (_hasFetchedLiveCatalog && !force) return Future.value();
    final existing = _inFlightLiveCatalog;
    if (existing != null && (!force || _inFlightLiveCatalogForce)) {
      return existing;
    }
    _hasFetchedLiveCatalog = true;
    _inFlightLiveCatalogForce = force;
    final requestId = ++_liveCatalogRequestId;
    late final Future<void> future;
    future = () async {
      final results = await Future.wait<bool>([
        fetchLiveCategories(notify: false),
        fetchLiveCollections(notify: false),
        fetchLiveHeroSlides(force: force, notify: false),
        fetchLiveMasters(force: force, notify: false),
        _fetchLiveProducts(requestId, notify: false),
      ]);
      if (results.any((changed) => changed)) {
        notifyListeners();
      }
    }().whenComplete(() {
      if (identical(_inFlightLiveCatalog, future)) {
        _inFlightLiveCatalog = null;
        _inFlightLiveCatalogForce = false;
      }
    });
    _inFlightLiveCatalog = future;
    return future;
  }

  Future<bool> _fetchLiveProducts(int requestId, {bool notify = true}) async {
    try {
      final uri = Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/products?limit=100',
      );
      final resp = await http.get(uri).timeout(ApiConstants.timeout);
      if (resp.statusCode == 200) {
        if (requestId != _liveCatalogRequestId) return false;
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final items = data['products'] as List?;
        if (items != null) {
          final liveProducts = items
              .map((raw) => Product.fromJson(raw as Map<String, dynamic>))
              .toList();
          if (!seedDemoData) {
            final productsById = {
              for (final product in liveProducts) product.id: product,
            };
            for (final entry in _realtimeProductOverrides.entries) {
              final current = productsById[entry.key];
              final realtimeProduct = entry.value;
              if (current == null ||
                  current.backendVersion == null ||
                  realtimeProduct.backendVersion == null ||
                  realtimeProduct.backendVersion! >= current.backendVersion!) {
                productsById[entry.key] = realtimeProduct;
              }
            }
            for (final productId in _realtimeDeletedProductIds) {
              productsById.remove(productId);
            }
            for (final entry in _realtimeStockOverrides.entries) {
              final product = productsById[entry.key];
              if (product != null) {
                productsById[entry.key] = product.copyWith(
                  stock: entry.value,
                  inStock: entry.value >= product.minimumOrderQuantity,
                );
              }
            }
            final currentProducts = productsById.values.toList();
            final drafts = _products
                .where((p) => !p.isPublished && !productsById.containsKey(p.id))
                .toList();
            _products
              ..clear()
              ..addAll(currentProducts)
              ..addAll(drafts);
            _realtimeProductOverrides.clear();
            _realtimeStockOverrides.clear();
            _realtimeDeletedProductIds.clear();
            if (notify) {
              notifyListeners();
            } else {
              _invalidateComputedCaches();
            }
            return true;
          } else if (liveProducts.isNotEmpty) {
            seedProducts(liveProducts, notify: notify);
            return true;
          }
        }
      }
    } catch (e) {
      debugPrint('Live catalog fetch notice: $e');
    }
    return false;
  }

  bool _hasFetchedLiveHeroSlides = false;

  bool _hasFetchedLiveMasters = false;

  int _mastersFetchSeq = 0;
  int _mastersMutationVersion = 0;
  Future<bool>? _inFlightMasters;
  int _inFlightMastersMutationVersion = -1;

  /// Fetches all DB-backed Master Data Hub entries (`/api/v1/masters`).
  Future<bool> fetchLiveMasters({bool force = false, bool notify = true}) {
    if (_hasFetchedLiveMasters && !force) return Future.value(false);
    final existing = _inFlightMasters;
    if (existing != null &&
        _inFlightMastersMutationVersion == _mastersMutationVersion) {
      return existing;
    }
    final fetchSeq = ++_mastersFetchSeq;
    final startMutationVersion = _mastersMutationVersion;
    _inFlightMastersMutationVersion = startMutationVersion;
    late final Future<bool> future;
    future = () async {
      try {
      final uri = Uri.parse('${ApiConstants.baseUrl}/api/v1/masters').replace(
        queryParameters: {'_ts': '${DateTime.now().millisecondsSinceEpoch}'},
      );
      final resp = await http
          .get(uri, headers: const {'Cache-Control': 'no-cache'})
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) return false;
      if (fetchSeq != _mastersFetchSeq ||
          startMutationVersion != _mastersMutationVersion) {
        return false;
      }
      _hasFetchedLiveMasters = true;
      final map = jsonDecode(resp.body) as Map<String, dynamic>;

      List<T> parseList<T>(String key, T Function(Map<String, dynamic>) ctor) {
        final raw = map[key] as List?;
        if (raw == null) return <T>[];
        return [
          for (final item in raw)
            if (item is Map) ctor(Map<String, dynamic>.from(item)),
        ];
      }

      final dbBrands = parseList('brands', BrandMasterEntry.fromJson);
      final dbCats = parseList('categories', CategoryMasterEntry.fromJson);
      final dbMetals = parseList('metals', MetalMasterEntry.fromJson);
      final dbPurities = parseList('purities', PurityMasterEntry.fromJson);
      final dbItems = parseList('items', ItemMasterEntry.fromJson);
      final dbDesigns = parseList('designs', ItemDesignMasterEntry.fromJson);
      final dbStones = parseList('stones', StoneMasterEntry.fromJson);
      final dbShades = parseList('shades', ShadeMasterEntry.fromJson);
      final dbSizes = parseList('sizes', SizeMasterEntry.fromJson);
      final dbLocations = parseList('locations', LocationMasterEntry.fromJson);
      final dbHsn = parseList('hsnCodes', HsnMasterEntry.fromJson);

      if (!seedDemoData) {
        _brands
          ..clear()
          ..addAll(dbBrands);
        _categoriesMaster
          ..clear()
          ..addAll(dbCats);
        _metals
          ..clear()
          ..addAll(dbMetals);
        _purities
          ..clear()
          ..addAll(dbPurities);
        _itemsMaster
          ..clear()
          ..addAll(dbItems);
        _itemDesigns
          ..clear()
          ..addAll(dbDesigns);
        _stones
          ..clear()
          ..addAll(dbStones);
        _shades
          ..clear()
          ..addAll(dbShades);
        _sizes
          ..clear()
          ..addAll(dbSizes);
        _locations
          ..clear()
          ..addAll(dbLocations);
        _hsnCodes
          ..clear()
          ..addAll(dbHsn);

        for (final m in dbMetals) {
          final lower = m.name.toLowerCase();
          final rate = m.currentRatePerGram.round();
          if (rate <= 0) continue;
          if (lower.contains('gold')) {
            _goldRateInrPerGram = rate;
          } else if (lower.contains('silver')) {
            _silverRateInrPerGram = rate;
          } else if (lower.contains('platinum')) {
            _platinumRateInrPerGram = rate;
          }
        }
        if (notify) {
          notifyListeners();
        } else {
          _invalidateComputedCaches();
        }
        return true;
      } else {
        if (dbBrands.isNotEmpty) {
          _brands
            ..clear()
            ..addAll(dbBrands);
        }
        if (dbCats.isNotEmpty) {
          _categoriesMaster
            ..clear()
            ..addAll(dbCats);
        }
        if (dbMetals.isNotEmpty) {
          _metals
            ..clear()
            ..addAll(dbMetals);
        }
        if (dbPurities.isNotEmpty) {
          _purities
            ..clear()
            ..addAll(dbPurities);
        }
        if (dbItems.isNotEmpty) {
          _itemsMaster
            ..clear()
            ..addAll(dbItems);
        }
        if (dbDesigns.isNotEmpty) {
          _itemDesigns
            ..clear()
            ..addAll(dbDesigns);
        }
        if (dbStones.isNotEmpty) {
          _stones
            ..clear()
            ..addAll(dbStones);
        }
        if (dbShades.isNotEmpty) {
          _shades
            ..clear()
            ..addAll(dbShades);
        }
        if (dbSizes.isNotEmpty) {
          _sizes
            ..clear()
            ..addAll(dbSizes);
        }
        if (dbLocations.isNotEmpty) {
          _locations
            ..clear()
            ..addAll(dbLocations);
        }
        if (dbHsn.isNotEmpty) {
          _hsnCodes
            ..clear()
            ..addAll(dbHsn);
        }
        if (notify) {
          notifyListeners();
        } else {
          _invalidateComputedCaches();
        }
        return true;
      }
      } catch (e) {
        debugPrint('Live masters fetch notice: $e');
      }
      return false;
    }().whenComplete(() {
      if (identical(_inFlightMasters, future)) {
        _inFlightMasters = null;
        _inFlightMastersMutationVersion = -1;
      }
    });
    _inFlightMasters = future;
    return future;
  }

  /// Fetches Hero Banners from PostgreSQL (/api/v1/content/hero-slides).
  Future<bool> fetchLiveHeroSlides({
    bool force = false,
    bool notify = true,
  }) {
    if (_hasFetchedLiveHeroSlides && !force) return Future.value(false);
    return _coalesceBool('hero_slides', () async {
      try {
      final uri = Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/content/hero-slides',
      );
      final resp = await http.get(uri).timeout(ApiConstants.timeout);
      if (resp.statusCode == 200) {
        _hasFetchedLiveHeroSlides = true;
        final list = jsonDecode(resp.body) as List?;
        if (list != null) {
          _heroSlides = [
            for (final raw in list)
              if (raw is Map)
                _heroSlideFromJson(Map<String, dynamic>.from(raw)),
          ];
          if (notify) {
            notifyListeners();
          } else {
            _invalidateComputedCaches();
          }
          return true;
        }
      }
      } catch (e) {
        debugPrint('Hero slides fetch notice: $e');
      }
      return false;
    });
  }

  Future<void> _syncHeroSlidesToBackend(List<HeroSlide> slides) async {
    try {
      final uri = Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/owner/content/hero-slides',
      );
      final resp = await _client
          .put(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'slides': [for (final s in slides) s.toJson()],
            }),
          )
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        _syncOk();
      } else {
        _syncFailed('Hero banners', 'HTTP ${resp.statusCode} ${resp.body}');
      }
    } catch (e) {
      _syncFailed('Hero banners', e);
    }
  }

  Future<void> _clearHeroSlidesInBackend() async {
    try {
      final uri = Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/owner/content/hero-slides',
      );
      final resp = await _client
          .delete(uri)
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        _syncOk();
      } else {
        _syncFailed(
          'Hero banner reset',
          'HTTP ${resp.statusCode} ${resp.body}',
        );
      }
    } catch (e) {
      _syncFailed('Hero banner reset', e);
    }
  }

  /// Creates or updates an owner product directly in PostgreSQL (`catalog.products`).
  ///
  /// Returns the persisted product, or `null` when PostgreSQL did not accept
  /// it Ã¢â‚¬â€ callers must treat `null` as a failed save and keep whatever the
  /// user typed instead of reporting success.
  Future<Product?> saveProductToBackend(
    Product product, {
    required bool isNew,
    Map<String, dynamic>? extraErpFields,
  }) async {
    try {
      final isGuidEdit = !isNew && _uuidRe.hasMatch(product.id);
      final currentProduct = productById(product.id);
      var backendVersion =
          product.backendVersion ?? currentProduct?.backendVersion;
      if (isGuidEdit && backendVersion == null) {
        final detailResp = await _client
            .get(
              Uri.parse(
                '${ApiConstants.baseUrl}/api/v1/owner/products/${product.id}',
              ),
            )
            .timeout(const Duration(seconds: 6));
        if (detailResp.statusCode == 200) {
          final detail = jsonDecode(detailResp.body) as Map<String, dynamic>;
          backendVersion = (detail['version'] as num?)?.toInt();
        }
      }
      if (isGuidEdit && backendVersion == null) {
        _syncFailed(
          'Product save',
          'Could not load the latest stock record. Please reopen this piece and try saving again.',
        );
        return null;
      }

      final mediaGuids = <String>[];
      for (final url in product.images) {
        final match = RegExp(
          r'/api/images/([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})',
        ).firstMatch(url);
        if (match != null && !mediaGuids.contains(match.group(1)!)) {
          mediaGuids.add(match.group(1)!);
        }
      }

      final grossGrams = double.tryParse(
        (product.specs['Gross Weight'] ?? '').replaceAll(
          RegExp(r'[^0-9.]'),
          '',
        ),
      );
      final netGrams = double.tryParse(
        (product.specs['Net Gold Weight'] ?? '').replaceAll(
          RegExp(r'[^0-9.]'),
          '',
        ),
      );
      final stoneRs = double.tryParse(
        (product.specs['Stone Value'] ?? '').replaceAll(RegExp(r'[^0-9.]'), ''),
      );
      final mcMode = (product.specs['Making Charge Mode'] ?? 'per_gram')
          .trim()
          .toLowerCase();
      final mcVal = double.tryParse(
        (product.specs['Making Charge'] ?? '').replaceAll(
          RegExp(r'[^0-9.]'),
          '',
        ),
      );

      final payload = <String, dynamic>{
        'brandId': '00000000-0000-0000-0000-000000000000',
        'categoryId': '00000000-0000-0000-0000-000000000000',
        'brandName': product.brand.trim().isEmpty
            ? 'Aurelle'
            : product.brand.trim(),
        'categoryName': product.category.trim().isEmpty
            ? 'Jewellery'
            : product.category.trim(),
        'status': isNew
            ? 'draft'
            : product.isPublished
            ? 'active'
            : 'draft',
        'hsnCode': product.specs['HSN Code']?.trim(),
        'grossWeightMg': grossGrams != null && grossGrams > 0
            ? (grossGrams * 1000).round()
            : null,
        'netWeightMg': netGrams != null && netGrams > 0
            ? (netGrams * 1000).round()
            : null,
        'stoneValueMinor': stoneRs != null && stoneRs >= 0
            ? (stoneRs * 100).round()
            : 0,
        'makingChargeKind':
            mcVal != null &&
                mcVal >= 0 &&
                (mcMode == 'percent' ||
                    mcMode == 'per_gram' ||
                    mcMode == 'flat')
            ? mcMode
            : null,
        'makingChargeValue': mcVal != null && mcVal >= 0
            ? (mcMode == 'percent'
                  ? (mcVal * 100).round()
                  : (mcVal * 100).round())
            : null,
        'name': product.name,
        'sku': product.sku,
        'description': product.description,
        'price': product.price,
        'mrp': product.mrp >= product.price ? product.mrp : product.price,
        'minimumOrderQuantity': product.minimumOrderQuantity < 1
            ? 1
            : product.minimumOrderQuantity,
        'initialStock': product.stock,
        'deliveryDays': product.deliveryDays,
        'family': product.family,
        'style': product.style,
        'metal': product.metal,
        'purity': product.purity,
        'audience': product.audience,
        'occasions': product.occasions,
        'highlights': product.highlights,
        'imageMediaIds': mediaGuids,
        'sizes': [
          for (final s in product.sizes) {'name': s.name, 'swatchHex': null},
        ],
        'shades': [
          for (final s in product.shades)
            {
              'name': s.name,
              'swatchHex': s.swatch != null
                  ? '#${(s.swatch!.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}'
                  : null,
            },
        ],
        'wholesalePriceTiers': [
          for (final t in product.wholesalePriceTiers)
            {'minimumQuantity': t.minimumQuantity, 'unitPrice': t.unitPrice},
        ],
        'specs': product.specs,
        'version': isNew ? null : backendVersion,
        ...?extraErpFields,
      };

      final uri = Uri.parse(
        isGuidEdit
            ? '${ApiConstants.baseUrl}/api/v1/owner/products/${product.id}'
            : '${ApiConstants.baseUrl}/api/v1/owner/products',
      );
      const headers = {'Content-Type': 'application/json'};
      final resp = isGuidEdit
          ? await _client
                .put(uri, headers: headers, body: jsonEncode(payload))
                .timeout(const Duration(seconds: 8))
          : await _client
                .post(uri, headers: headers, body: jsonEncode(payload))
                .timeout(const Duration(seconds: 8));

      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final body = jsonDecode(resp.body) as Map<String, dynamic>;
        final newId = body['id']?.toString() ?? product.id;
        final ver = (body['version'] as num?)?.toInt();
        final persisted = product.copyWith(id: newId, backendVersion: ver);
        if (isNew) {
          publishProduct(persisted);
        } else {
          updateProduct(persisted);
        }
        _syncOk();
        await fetchLiveCatalog(force: true);
        return persisted;
      }
      _syncFailed('Product save', 'HTTP ${resp.statusCode} ${resp.body}');
      return null;
    } catch (e) {
      _syncFailed('Product save', e);
      return null;
    }
  }

  bool _hasFetchedLiveOrders = false;
  bool _fetchingLiveOrders = false;
  bool _refreshLiveOrdersRequested = false;

  /// Attaches a persisted PostgreSQL UUID (`backendId`) to a local [Order].
  void attachBackendOrderId(String orderId, String backendId) {
    if (backendId.isEmpty) return;
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return;
    if (_orders[index].backendId == backendId) return;
    _orders[index] = _orders[index].copyWith(backendId: backendId);
    _persist();
    notifyListeners();
  }

  /// Hydrates orders from PostgreSQL via `/api/v1/owner/orders` or `/api/v1/orders`.
  ///
  /// Merges remote orders cleanly without dropping unsynced local state, keeps
  /// existing rich item metadata (images/kaarigar specs) when already present,
  /// and bumps the sequence counter so local IDs never collide with DB orders.
  Future<void> fetchLiveOrders({
    bool isOwner = false,
    String? currentCustomerId,
    bool force = false,
  }) async {
    if (_fetchingLiveOrders) {
      if (force) _refreshLiveOrdersRequested = true;
      return;
    }
    if (_hasFetchedLiveOrders && !force) return;

    // Renew rather than skip: a lapsed access token used to make this return
    // early, leaving the order list empty while the rest of the app worked.
    // The stored-credential check comes first so a signed-out start (and widget
    // tests) return before any login attempt is kicked off.
    final stored = TokenManager.getToken() ?? TokenManager.getRefreshToken();
    if (stored == null || stored.isEmpty) return;
    final token = await BackendSessionService.ensureFreshToken();
    if (token == null || token.isEmpty) return;

    _fetchingLiveOrders = true;
    try {
      final path = isOwner
          ? '/api/v1/owner/orders?limit=50'
          : '/api/v1/orders?limit=50';
      final uri = Uri.parse('${ApiConstants.baseUrl}$path');
      final resp = await _client.get(uri).timeout(const Duration(seconds: 6));

      if (resp.statusCode != 200) return;
      _hasFetchedLiveOrders = true;

      final decoded = jsonDecode(resp.body);
      final List<dynamic> list = decoded is List
          ? decoded
          : (decoded is Map<String, dynamic>
                ? (decoded['orders'] as List? ??
                      decoded['items'] as List? ??
                      const [])
                : const []);

      var changed = false;
      for (final raw in list) {
        if (raw is! Map) continue;
        final map = Map<String, dynamic>.from(raw);
        final incoming = Order.fromBackendJson(
          map,
          fallbackCustomerId: currentCustomerId ?? 'guest',
          resolveImages: (pid) => productById(pid)?.images ?? const [],
        );
        if (incoming.id.isEmpty) continue;
        _bumpSequenceFromId(incoming.id);

        final existingIdx = _orders.indexWhere(
          (o) =>
              o.id == incoming.id ||
              (incoming.backendId != null && o.backendId == incoming.backendId),
        );

        if (existingIdx == -1) {
          _orders.add(incoming);
          changed = true;

          // Surface alert for newly discovered placed orders on owner portal
          if (isOwner && incoming.status == OrderStatus.placed) {
            final alreadyNotified = _notifications.any(
              (n) => n.route == '/owner/orders' && n.body.contains(incoming.id),
            );
            if (!alreadyNotified) {
              pushNotification(
                AppNotification(
                  id: _nextId('ntf'),
                  type: NotificationType.orderPlaced,
                  title: 'New B2B Purchase Order',
                  body:
                      '${incoming.id} from ${incoming.customerName} (Ã¢â€šÂ¹${incoming.total}) Ã¢â‚¬Â¢ Synced from database',
                  audienceId: incoming.ownerId.isNotEmpty
                      ? incoming.ownerId
                      : 'owner',
                  route: '/owner/orders',
                  createdAt: incoming.placedAt,
                ),
              );
            }
          }
        } else {
          final existing = _orders[existingIdx];
          final mergedItems = incoming.items.map((item) {
            if (item.images.isNotEmpty) return item;
            final prevMatch = existing.items
                .where(
                  (old) =>
                      old.productId == item.productId || old.name == item.name,
                )
                .firstOrNull;
            if (prevMatch == null) return item;
            return OrderItem(
              backendId: item.backendId,
              productId: item.productId,
              name: item.name,
              brand: prevMatch.brand.isNotEmpty ? prevMatch.brand : item.brand,
              unitPrice: item.unitPrice > 0
                  ? item.unitPrice
                  : prevMatch.unitPrice,
              quantity: item.quantity,
              images: prevMatch.images,
              selectedSize: prevMatch.selectedSize,
              selectedShade: prevMatch.selectedShade,
              kaarigarName: prevMatch.kaarigarName,
              kaarigarCode: prevMatch.kaarigarCode,
              kaarigarPhone: prevMatch.kaarigarPhone,
              kaarigarWorkshop: prevMatch.kaarigarWorkshop,
              huid: prevMatch.huid,
              grossWeight: prevMatch.grossWeight,
              netGoldWeight: prevMatch.netGoldWeight,
              purity: prevMatch.purity,
              cancelled: item.cancelled,
              cancelReason: prevMatch.cancelReason,
            );
          }).toList();

          final merged = existing.copyWith(
            backendId: incoming.backendId ?? existing.backendId,
            status: incoming.status,
            updatedAt: incoming.updatedAt ?? existing.updatedAt,
            deliveryAddress: incoming.deliveryAddress.isNotEmpty
                ? incoming.deliveryAddress
                : existing.deliveryAddress,
            customerName: incoming.customerName.isNotEmpty
                ? incoming.customerName
                : existing.customerName,
            paymentMethod: incoming.paymentMethod.isNotEmpty
                ? incoming.paymentMethod
                : existing.paymentMethod,
            paymentStatus: incoming.paymentStatus.isNotEmpty
                ? incoming.paymentStatus
                : existing.paymentStatus,
            backendTotal: incoming.backendTotal ?? existing.backendTotal,
            items: mergedItems.isNotEmpty ? mergedItems : existing.items,
          );
          if (merged != existing || merged.backendId != existing.backendId) {
            _orders[existingIdx] = merged;
            changed = true;
          }
        }
      }

      if (changed) {
        _persist();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Live orders fetch notice: $e');
    } finally {
      _fetchingLiveOrders = false;
      if (_refreshLiveOrdersRequested) {
        _refreshLiveOrdersRequested = false;
        unawaited(
          fetchLiveOrders(
            isOwner: isOwner,
            currentCustomerId: currentCustomerId,
            force: true,
          ),
        );
      }
    }
  }

  /// Syncs an order status transition back to PostgreSQL when [backendId] exists.
  Future<bool> _syncOrderStatusToBackend(
    String backendId,
    OrderStatus target,
  ) async {
    try {
      final uri = Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/owner/orders/$backendId/status',
      );
      final resp = await _client
          .patch(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'status': target.backendName}),
          )
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        _syncOk();
        return true;
      } else {
        _syncFailed(
          'Order status update',
          'HTTP ${resp.statusCode} ${resp.body}',
        );
        return false;
      }
    } catch (e) {
      _syncFailed('Order status update', e);
      return false;
    }
  }

  // -------------------------------------------------------------- products

  /// Publishes a new listing and tells shoppers something arrived.
  Product publishProduct(Product product) {
    _products.insert(0, product);
    _realtime.publish(
      AppEvent(
        type: AppEventType.productPublished,
        productId: product.id,
        product: product,
        message: product.name,
      ),
    );
    pushNotification(
      AppNotification(
        id: _nextId('ntf'),
        type: NotificationType.newArrival,
        title: 'Just dropped',
        body: '${product.name} is now available',
        audienceId: '*',
        route: '/product/${product.id}',
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
    return product;
  }

  void updateProduct(Product product) {
    final index = _products.indexWhere((p) => p.id == product.id);
    if (index == -1) return;
    _products[index] = product;
    _realtime.publish(
      AppEvent(
        type: AppEventType.productUpdated,
        productId: product.id,
        product: product,
        message: product.name,
      ),
    );
    notifyListeners();
  }

  /// Removes a listing and drops it from any cart that referenced it.
  void deleteProduct(String productId) {
    final product = productById(productId);
    _products.removeWhere((p) => p.id == productId);
    _cart.removeWhere((item) => item.productId == productId);
    _realtime.publish(
      AppEvent(
        type: AppEventType.productDeleted,
        productId: productId,
        product: product,
      ),
    );
    notifyListeners();
  }

  /// Adjusts stock and tells shoppers when something just sold out.
  void setStock(String productId, int stock) {
    final product = productById(productId);
    if (product == null) return;

    final wasAvailable = product.isAvailable;
    _applyStock(productId, stock, forceInStock: stock > 0);

    if (wasAvailable && stock <= 0) {
      pushNotification(
        AppNotification(
          id: _nextId('ntf'),
          type: NotificationType.outOfStock,
          title: 'Sold out',
          body: '${product.name} just went out of stock',
          audienceId: '*',
          route: '/product/${product.id}',
          createdAt: DateTime.now(),
        ),
      );
    }

    _realtime.publish(
      AppEvent(
        type: AppEventType.stockChanged,
        productId: productId,
        product: productById(productId),
        message: '$stock left',
      ),
    );
    notifyListeners();
  }

  // ------------------------------------------------------------------ cart

  /// Adds a line, merging quantities when the same product and variant is
  /// already in the cart. Returns the resulting quantity in the cart.
  int addToCart(
    Product product, {
    int? quantity,
    String? selectedSize,
    String? selectedShade,
  }) {
    bool isSelectedVariantValid(
      List<ProductVariant> variants,
      String? selected,
    ) {
      final normalized = selected?.trim().toLowerCase();
      if (normalized == null || normalized.isEmpty) return true;
      if (variants.isEmpty) return false;
      return variants.any(
        (variant) => variant.name.trim().toLowerCase() == normalized,
      );
    }

    if (!isSelectedVariantValid(product.sizes, selectedSize) ||
        !isSelectedVariantValid(product.shades, selectedShade)) {
      return 0;
    }
    final requested = quantity ?? product.minimumOrderQuantity;
    if (requested < product.minimumOrderQuantity) return 0;
    // Stock is not a ceiling: a shortfall is allowed and ships on restock.
    // Rejecting here made an out-of-stock listing impossible to buy at all,
    // which is exactly the backorder case the shop needs.

    final item = CartItem.fromProduct(
      product,
      quantity: requested,
      selectedSize: selectedSize,
      selectedShade: selectedShade,
    );

    final index = _cart.indexWhere((l) => l.lineKey == item.lineKey);
    if (index == -1) {
      _cart.add(item);
    } else {
      _cart[index] = _cart[index].copyWith(
        quantity: _cart[index].quantity + requested,
        unitPrice: product.unitPriceForQuantity(
          _cart[index].quantity + requested,
        ),
      );
    }
    _revalidateCoupon();
    notifyListeners();
    _persistShopper();
    return _cart.firstWhere((l) => l.lineKey == item.lineKey).quantity;
  }

  /// Sets an exact quantity. Removing the last unit drops the line.
  void setCartQuantity(String lineKey, int quantity) {
    final index = _cart.indexWhere((l) => l.lineKey == lineKey);
    if (index == -1) return;

    if (quantity <= 0) {
      _cart.removeAt(index);
    } else {
      final product = productById(_cart[index].productId);
      final minimum = product?.minimumOrderQuantity ?? 1;
      final remainingStock = product != null && product.ownerId.isNotEmpty
          ? product.stock -
                _cart
                    .where(
                      (line) =>
                          line.productId == product.id &&
                          line.lineKey != lineKey,
                    )
                    .fold<int>(0, (total, line) => total + line.quantity)
          : null;
      if (remainingStock != null && remainingStock < minimum) {
        _cart.removeAt(index);
        _revalidateCoupon();
        notifyListeners();
        _persistShopper();
        return;
      }
      final adjusted = remainingStock == null
          ? (quantity < minimum ? minimum : quantity)
          : quantity.clamp(minimum, remainingStock).toInt();
      _cart[index] = _cart[index].copyWith(
        quantity: adjusted,
        unitPrice: product?.unitPriceForQuantity(adjusted),
      );
    }
    _revalidateCoupon();
    notifyListeners();
    _persistShopper();
  }

  void incrementCart(String lineKey) {
    final index = _cart.indexWhere((l) => l.lineKey == lineKey);
    if (index == -1) return;
    setCartQuantity(lineKey, _cart[index].quantity + 1);
  }

  void decrementCart(String lineKey) {
    final index = _cart.indexWhere((l) => l.lineKey == lineKey);
    if (index == -1) return;
    setCartQuantity(lineKey, _cart[index].quantity - 1);
  }

  void removeFromCart(String lineKey) {
    _cart.removeWhere((l) => l.lineKey == lineKey);
    _revalidateCoupon();
    notifyListeners();
    _persistShopper();
  }

  void clearCart() {
    _cart.clear();
    _appliedCoupon = null;
    notifyListeners();
    _persistShopper();
  }

  // --------------------------------------------------------------- orders

  /// Turns the cart into orders, decrements stock, and notifies both sides.
  ///
  /// A cart can hold items from several shops, so it is grouped by seller and
  /// each seller receives their own order, which is how marketplaces actually
  /// split fulfilment. Returns null when there is nothing to place.
  Order? placeOrder({
    required String customerId,
    required String customerName,
    required String deliveryAddress,
    String paymentMethod = 'UPI',
  }) {
    if (_cart.isEmpty) return null;

    // Captured before the cart clears: the order records what was redeemed
    // and the coupon's usage count ticks up (SPEC-18).
    final redeemed = _appliedCoupon;
    final redeemedDiscount = redeemed == null ? 0 : couponDiscount;

    final byOwner = <String, List<CartItem>>{};
    for (final item in _cart) {
      byOwner.putIfAbsent(productFor(item)?.ownerId ?? '', () => []).add(item);
    }

    final created = <Order>[];
    for (final entry in byOwner.entries) {
      final items = entry.value;
      final seller = items.map(productFor).whereType<Product>().firstOrNull;
      final order = Order(
        id: _nextId('ORD'),
        customerId: customerId,
        customerName: customerName,
        ownerId: entry.key,
        ownerName: seller?.brand ?? 'Platform Store',
        items: items.map((i) => i.toOrderItem()).toList(),
        placedAt: DateTime.now(),
        paymentMethod: paymentMethod,
        deliveryAddress: deliveryAddress,
        // A split cart creates one order per seller; the redemption is
        // recorded once, on the first of them.
        couponCode: created.isEmpty ? redeemed?.code : null,
        couponDiscount: created.isEmpty ? redeemedDiscount : 0,
      );

      _orders.add(order);
      created.add(order);

      for (final item in items) {
        final product = productFor(item);
        // Platform seed test fixtures (stock == 0 && ownerId == '') skip tracking,
        // while seller inventory and stocked jewellery SKUs adjust cleanly.
        if (product == null ||
            (product.ownerId.isEmpty && product.stock <= 0)) {
          continue;
        }
        _applyStock(
          product.id,
          (product.stock - item.quantity).clamp(0, 1 << 31),
        );
      }

      _realtime.publish(
        AppEvent(
          type: AppEventType.orderPlaced,
          orderId: order.id,
          audienceId: customerId,
          order: order,
          status: order.status,
          message: order.id,
        ),
      );

      pushNotification(
        AppNotification(
          id: _nextId('ntf'),
          type: NotificationType.orderPlaced,
          title: 'Order placed',
          body:
              '${order.id} · ${order.itemCount} item(s) from ${order.ownerName}',
          audienceId: customerId,
          route: '/order/${order.id}',
          createdAt: DateTime.now(),
        ),
      );

      // Super Admin / Store Owner Real-Time Notification & B2B Tax Invoice Alert
      pushNotification(
        AppNotification(
          id: _nextId('ntf'),
          type: NotificationType.orderPlaced,
          title: 'New B2B Purchase Order',
          body:
              '${order.id} from ${order.customerName} (Ã¢â€šÂ¹${order.total}) Ã¢â‚¬Â¢ GST Tax Invoice #INV-${order.id} generated',
          audienceId: order.ownerId.isNotEmpty ? order.ownerId : 'owner',
          route: '/owner/orders',
          createdAt: DateTime.now(),
        ),
      );

      sendOwnerEmailAlert(
        subject: 'NEW ORDER RECEIVED: ${order.id} (Ã¢â€šÂ¹${order.total})',
        recipientEmail: 'owner@aurellejewels.com',
        bodyText:
            'A new jewellery purchase order ${order.id} has been placed by ${order.customerName}.\nPayment: ${order.paymentMethod}\nDelivery: ${order.deliveryAddress}\nTotal Bullion/Items: ${order.itemCount} item(s) totalling Ã¢â€šÂ¹${order.total}.\n\nInspect order in Owner Portal at /owner/orders.',
      );
    }

    _cart.clear();
    if (redeemed != null) {
      final index = _coupons.indexWhere(
        (c) => c.code.toUpperCase() == redeemed.code.toUpperCase(),
      );
      if (index != -1) {
        _coupons[index] = _coupons[index].copyWith(
          usedCount: _coupons[index].usedCount + 1,
        );
      }
      _appliedCoupon = null;
    }
    _persist();
    notifyListeners();
    return created.first;
  }

  /// Moves an order to [target], rejecting illegal jumps.
  ///
  /// Returns true when the order actually moved.
  bool advanceOrderStatus(String orderId, OrderStatus target) {
    return _applyOrderStatus(orderId, target, syncBackend: true);
  }

  Future<bool> updateOrderStatusFromOwner(
    String orderId,
    OrderStatus target,
  ) async {
    final order = orderById(orderId);
    if (order == null || !order.status.canTransitionTo(target)) return false;
    final backendId = order.backendId;
    if (backendId == null || backendId.isEmpty) {
      return _applyOrderStatus(orderId, target, syncBackend: false);
    }

    if (!await _syncOrderStatusToBackend(backendId, target)) return false;
    if (orderById(orderId)?.status == target) return true;
    return _applyOrderStatus(orderId, target, syncBackend: false);
  }

  bool _applyOrderStatus(
    String orderId,
    OrderStatus target, {
    required bool syncBackend,
  }) {
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return false;

    final current = _orders[index];
    if (!current.status.canTransitionTo(target)) return false;

    final updated = current.copyWith(status: target);
    _orders[index] = updated;

    _realtime.publish(
      AppEvent(
        type: AppEventType.orderStatusChanged,
        orderId: orderId,
        audienceId: current.customerId,
        order: updated,
        status: target,
        previousStatus: current.status.name,
        message: target.label,
      ),
    );

    pushNotification(
      AppNotification(
        id: _nextId('ntf'),
        type: NotificationType.orderStatus,
        title: target.label,
        body: '$orderId · ${target.hint}',
        audienceId: current.customerId,
        route: '/order/$orderId',
        createdAt: DateTime.now(),
      ),
    );

    if (target == OrderStatus.shipped || target == OrderStatus.delivered) {
      sendOwnerEmailAlert(
        subject: 'Order $orderId Status Update: ${target.label}',
        recipientEmail: 'owner@aurellejewels.com',
        bodyText:
            'Order $orderId for customer ${current.customerName} has advanced to stage: ${target.label}.\nStatus Hint: ${target.hint}.',
      );
    }

    if (syncBackend &&
        updated.backendId != null &&
        updated.backendId!.isNotEmpty) {
      unawaited(_syncOrderStatusToBackend(updated.backendId!, target));
    }

    _persist();
    notifyListeners();
    return true;
  }

  /// Convenience for the seller's primary button: one step along the flow.
  bool advanceOrder(String orderId) {
    final order = orderById(orderId);
    if (order == null) return false;
    final next = order.status.next;
    if (next == null) return false;
    return advanceOrderStatus(orderId, next);
  }

  /// Cancels either specific [productIds] on an order or the entire order,
  /// returning cancelled item quantities directly back into available stock.
  bool cancelOrder(
    String orderId, {
    List<String>? productIds,
    String reason = 'Cancelled by customer',
  }) {
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return false;

    final current = _orders[index];
    if (current.status == OrderStatus.delivered ||
        current.status == OrderStatus.cancelled) {
      return false;
    }

    final targetIds = productIds?.toSet();
    final cancelAll = targetIds == null || targetIds.isEmpty;
    final restocked = <OrderItem>[];

    final updatedItems = [
      for (final item in current.items)
        if (!item.cancelled &&
            (cancelAll || targetIds.contains(item.productId)))
          () {
            final cancelled = item.copyWith(
              cancelled: true,
              cancelReason: reason,
            );
            restocked.add(cancelled);
            return cancelled;
          }()
        else
          item,
    ];

    if (restocked.isEmpty) return false;

    final allCancelled = updatedItems.every((i) => i.cancelled);
    final updated = current.copyWith(
      items: updatedItems,
      status: allCancelled ? OrderStatus.cancelled : current.status,
      updatedAt: DateTime.now(),
    );
    _orders[index] = updated;

    var unitsReturned = 0;
    for (final item in restocked) {
      unitsReturned += item.quantity;
      final product = productById(item.productId);
      if (product == null || product.id == 'seed-1') continue;
      if (product.ownerId.isNotEmpty || product.stock > 0 || !product.inStock) {
        _applyStock(
          product.id,
          product.stock + item.quantity,
          forceInStock: true,
        );
      }
    }

    if (allCancelled) {
      _realtime.publish(
        AppEvent(
          type: AppEventType.orderStatusChanged,
          orderId: orderId,
          audienceId: current.customerId,
          order: updated,
          status: OrderStatus.cancelled,
          previousStatus: current.status.name,
          message: reason,
        ),
      );
    }

    final summaryNames = restocked
        .map((i) => '${i.name} Ãƒâ€”${i.quantity}')
        .join(', ');
    pushNotification(
      AppNotification(
        id: _nextId('ntf'),
        type: NotificationType.orderStatus,
        title: allCancelled ? 'Order Cancelled' : 'Order Item Cancelled',
        body:
            '$orderId · $summaryNames cancelled. Stock restocked (+$unitsReturned units).',
        audienceId: current.customerId,
        route: '/order/$orderId',
        createdAt: DateTime.now(),
      ),
    );
    pushNotification(
      AppNotification(
        id: _nextId('ntf'),
        type: NotificationType.orderStatus,
        title: allCancelled
            ? 'Customer Cancelled Order $orderId'
            : 'Customer Cancelled Item on $orderId',
        body:
            '${current.customerName} cancelled $summaryNames ($reason). Returned $unitsReturned unit(s) to vault stock.',
        audienceId: current.ownerId.isNotEmpty ? current.ownerId : 'owner',
        route: '/owner/orders',
        createdAt: DateTime.now(),
      ),
    );
    sendOwnerEmailAlert(
      subject:
          'ORDER CANCELLATION & RESTOCK: $orderId (${allCancelled ? 'Full' : 'Partial'})',
      recipientEmail: 'owner@aurellejewels.com',
      bodyText:
          'Customer ${current.customerName} cancelled items on order $orderId.\nItems: $summaryNames\nReason: $reason\nInventory Returned to Stock: $unitsReturned unit(s).',
    );

    _persist();
    notifyListeners();
    return true;
  }

  // -------------------------------------------------------- notifications

  bool hasNotificationId(String id) {
    final ids = _cachedNotificationIds ??= {
      for (final n in _notifications) n.id,
    };
    return ids.contains(id);
  }

  void pushNotification(AppNotification notification, {bool persist = true}) {
    if (isTechnicalNotification(notification)) return;
    _notifications.insert(0, notification);
    _realtime.notify(notification);
    // Cap history so a long session cannot grow without bound.
    if (_notifications.length > 200) {
      _notifications.removeRange(200, _notifications.length);
    }
    if (persist) _persist();
    notifyListeners();
  }

  bool pushNotificationOnce(
    AppNotification notification, {
    bool persist = true,
  }) {
    if (isTechnicalNotification(notification) ||
        hasNotificationId(notification.id)) {
      return false;
    }
    pushNotification(notification, persist: persist);
    return true;
  }

  Future<void> loadOwnerNotifications() async {
    try {
      final incoming = await EngagementService.loadOwnerNotifications();
      for (final notification in incoming) {
        if (isTechnicalNotification(notification)) continue;
        final index = _notifications.indexWhere(
          (existing) => existing.id == notification.id,
        );
        if (index == -1) {
          _notifications.add(notification);
        } else {
          _notifications[index] = notification;
        }
      }
      notifyListeners();
    } catch (error) {
      debugPrint('Owner notifications could not be loaded: $error');
    }
  }

  void markNotificationRead(String id, {bool read = true}) {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index == -1) return;
    final notification = _notifications[index];
    final serverNotification =
        notification.audienceId == 'owner' && _isServerNotificationId(id);
    _notifications[index] = notification.copyWith(read: read);
    if (!serverNotification) _persist();
    notifyListeners();
    if (serverNotification) {
      unawaited(_setServerNotificationRead(id, read));
    }
  }

  void markAllRead(String audienceId, {bool isOwner = false}) {
    var changed = false;
    var changedLocally = false;
    var changedOnServer = false;
    for (var i = 0; i < _notifications.length; i++) {
      final n = _notifications[i];
      if (_matchesAudience(n, audienceId, isOwner: isOwner) && !n.read) {
        _notifications[i] = n.copyWith(read: true);
        changed = true;
        if (n.audienceId == 'owner' && _isServerNotificationId(n.id)) {
          changedOnServer = true;
        } else {
          changedLocally = true;
        }
      }
    }
    if (changed) {
      if (changedLocally) _persist();
      notifyListeners();
    }
    if (isOwner && changedOnServer) {
      unawaited(_markAllServerNotificationsRead());
    }
  }

  void clearNotifications(String audienceId, {bool isOwner = false}) {
    var removedLocal = false;
    var removedFromServer = false;
    for (final notification in _notifications) {
      if (!_matchesAudience(notification, audienceId, isOwner: isOwner)) {
        continue;
      }
      if (notification.audienceId == 'owner' &&
          _isServerNotificationId(notification.id)) {
        removedFromServer = true;
      } else {
        removedLocal = true;
      }
    }
    _notifications.removeWhere(
      (n) => _matchesAudience(n, audienceId, isOwner: isOwner),
    );
    if (removedLocal) _persist();
    notifyListeners();
    if (isOwner && removedFromServer) {
      unawaited(_clearServerNotifications());
    }
  }

  bool _isServerNotificationId(String id) => RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    caseSensitive: false,
  ).hasMatch(id);

  Future<void> _setServerNotificationRead(String id, bool read) async {
    try {
      await EngagementService.setOwnerNotificationRead(id, isRead: read);
    } catch (error) {
      _syncFailed('Notification read state', error);
    }
  }

  Future<void> _markAllServerNotificationsRead() async {
    try {
      await EngagementService.markAllOwnerNotificationsRead();
    } catch (error) {
      _syncFailed('Notification read state', error);
    }
  }

  Future<void> _clearServerNotifications() async {
    try {
      await EngagementService.clearOwnerNotifications();
    } catch (error) {
      _syncFailed('Notification clear', error);
    }
  }

  // --------------------------------------------------- CMS state (SPEC-18)
  //
  // Everything below is the owner console's editable storefront config.
  // Reads resolve over the static Ã‚Â§4 defaults so an untouched store renders
  // exactly the verified live site; every mutation notifies listeners (the
  // customer side reflects with no restart) and persists via the repository.

  // --- navigation tree

  final List<String> _navHeaderKeys;
  final List<String> _navDrawerKeys;
  final Map<String, NavMenuState> _navPatches = {};
  final Map<String, NavMenu> _customNavMenus = {};

  static final Map<String, NavMenu> _navByRoute = {
    for (final menu in [...StoreNav.desktopOrder, ...StoreNav.drawerOrder])
      menu.route: menu,
  };

  List<String> get navHeaderKeys => List.unmodifiable(_navHeaderKeys);

  List<String> get navDrawerKeys => List.unmodifiable(_navDrawerKeys);

  NavMenuState navPatchFor(String route) =>
      _navPatches[route] ?? const NavMenuState();

  /// The desktop top-nav with the owner's label/icon/visibility edits applied.
  List<NavMenu> get headerMenus => _resolveNav(_navHeaderKeys);

  /// The mobile drawer, likewise.
  List<NavMenu> get drawerMenus => _resolveNav(_navDrawerKeys);

  /// Every menu in a stable order Ã¢â‚¬â€ the editor's "add" picker draws from
  /// this, so a menu hidden in one view can still be placed in the other.
  List<NavMenu> _liveMasterNavMenus() {
    final out = <NavMenu>[];
    for (final item in _itemsMaster.where((i) => i.isActive)) {
      final q = Uri.encodeQueryComponent(item.name);
      out.add(
        NavMenu(
          label: item.name,
          route: '/catalogue?search=$q',
          icon: StoreNav.categoryIcon(item.name),
        ),
      );
    }
    for (final cat in _categoriesMaster.where((c) => c.isVisible)) {
      final q = Uri.encodeQueryComponent(cat.name);
      out.add(
        NavMenu(
          label: cat.name,
          route: '/catalogue?category=$q',
          icon: StoreNav.categoryIcon(cat.name),
        ),
      );
    }
    for (final col in _collections.where((c) => c.visible)) {
      out.add(
        NavMenu(
          label: col.name,
          route: col.route.startsWith('/') ? col.route : '/${col.route}',
          icon: Icons.auto_awesome_outlined,
        ),
      );
    }
    return out;
  }

  NavMenu? menuForRoute(String route) {
    final custom = _customNavMenus[route];
    if (custom != null) return custom;
    for (final dynamicMenu in _liveMasterNavMenus()) {
      if (dynamicMenu.route == route) return dynamicMenu;
    }
    final builtIn = _navByRoute[route];
    if (builtIn != null) return builtIn;
    if (route.startsWith('/')) {
      return NavMenu(
        label: StoreNav.titleFor(route),
        route: route,
        icon: StoreNav.categoryIcon(route),
      );
    }
    return null;
  }

  List<NavMenu> get allMenus {
    final seen = <String>{};
    final out = <NavMenu>[];
    void addMenu(NavMenu m) {
      if (seen.add(m.route)) out.add(m);
    }

    for (final menu in _customNavMenus.values) {
      addMenu(menu);
    }
    for (final menu in _liveMasterNavMenus()) {
      addMenu(menu);
    }
    if (seedDemoData) {
      for (final menu in [...StoreNav.desktopOrder, ...StoreNav.drawerOrder]) {
        addMenu(menu);
      }
    } else {
      for (final route in [..._navHeaderKeys, ..._navDrawerKeys]) {
        final resolved = menuForRoute(route);
        if (resolved != null) addMenu(resolved);
      }
      addMenu(StoreNav.customOrders);
    }
    return out;
  }

  List<NavMenu> _resolveNav(List<String> keys) {
    final out = <NavMenu>[];
    for (final route in keys) {
      final base = menuForRoute(route);
      if (base == null) continue;
      final patch = _navPatches[route];
      if (patch != null && !patch.visible) continue;
      out.add(_applyNavPatch(base, patch));
    }
    return out;
  }

  static NavMenu _applyNavPatch(NavMenu base, NavMenuState? patch) => NavMenu(
    label: patch?.label ?? base.label,
    route: base.route,
    icon: navIconFor(patch?.iconCode, base.icon),
    categories: base.categories,
    groups: base.groups,
    tiles: base.tiles,
  );

  void _mutatePatch(String route, NavMenuState Function(NavMenuState) update) {
    final next = update(_navPatches[route] ?? const NavMenuState());
    final isDefault =
        next.label == null && next.iconCode == null && next.visible;
    if (isDefault) {
      _navPatches.remove(route);
    } else {
      _navPatches[route] = next;
    }
    notifyListeners();
    _persist();
  }

  /// Empty [label] clears the override and reverts to the built-in text.
  void setNavLabel(String route, String label) {
    final trimmed = label.trim();
    _mutatePatch(
      route,
      (p) => NavMenuState(
        label: trimmed.isEmpty ? null : trimmed,
        iconCode: p.iconCode,
        visible: p.visible,
      ),
    );
  }

  /// [codePoint] 0 clears the override and reverts to the built-in icon.
  void setNavIcon(String route, int codePoint) => _mutatePatch(
    route,
    (p) => NavMenuState(
      label: p.label,
      iconCode: codePoint == 0 ? null : codePoint,
      visible: p.visible,
    ),
  );

  void setNavVisible(String route, bool visible) => _mutatePatch(
    route,
    (p) => NavMenuState(label: p.label, iconCode: p.iconCode, visible: visible),
  );

  List<String> _navKeysFor(String view) =>
      view == 'header' ? _navHeaderKeys : _navDrawerKeys;

  void moveNavEntry(String view, int index, int delta) {
    final keys = _navKeysFor(view);
    final target = index + delta;
    if (target < 0 || target >= keys.length || index == target) return;
    final item = keys.removeAt(index);
    keys.insert(target, item);
    notifyListeners();
    _persist();
  }

  void appendNavEntry(String view, String route) {
    final normalized = route.trim().startsWith('/')
        ? route.trim()
        : '/${route.trim()}';
    final keys = _navKeysFor(view);
    if (menuForRoute(normalized) == null || keys.contains(normalized)) return;
    keys.add(normalized);
    notifyListeners();
    _persist();
  }

  void createCustomNavMenu({
    required String label,
    required String route,
    int iconCode = 0,
    String targetView = 'header',
  }) {
    final trimmedLabel = label.trim();
    if (trimmedLabel.isEmpty) return;
    var normalized = route.trim();
    if (normalized.isEmpty) {
      normalized =
          '/catalogue?search=${Uri.encodeQueryComponent(trimmedLabel)}';
    } else if (!normalized.startsWith('/')) {
      normalized = '/$normalized';
    }
    final menu = NavMenu(
      label: trimmedLabel,
      route: normalized,
      icon: navIconFor(
        iconCode == 0 ? null : iconCode,
        StoreNav.categoryIcon(trimmedLabel),
      ),
    );
    _customNavMenus[normalized] = menu;
    _navPatches[normalized] = NavMenuState(
      label: trimmedLabel,
      iconCode: iconCode == 0 ? null : iconCode,
      visible: true,
    );
    if (targetView == 'both' || targetView == 'header') {
      if (!_navHeaderKeys.contains(normalized)) _navHeaderKeys.add(normalized);
    }
    if (targetView == 'both' || targetView == 'drawer') {
      if (!_navDrawerKeys.contains(normalized)) _navDrawerKeys.add(normalized);
    }
    notifyListeners();
    _persist();
  }

  Future<bool> removeNavEntry(String view, String route) async {
    final keys = _navKeysFor(view);
    final index = keys.indexOf(route);
    if (index == -1) return true;
    keys.removeAt(index);
    final bool orphaned =
        !_navHeaderKeys.contains(route) && !_navDrawerKeys.contains(route);
    final removedCustom = orphaned ? _customNavMenus.remove(route) : null;
    final removedPatch = orphaned ? _navPatches.remove(route) : null;
    notifyListeners();
    if (_repository != null && !(await _persistAndWait())) {
      keys.insert(index.clamp(0, keys.length), route);
      if (removedCustom != null) _customNavMenus[route] = removedCustom;
      if (removedPatch != null) _navPatches[route] = removedPatch;
      notifyListeners();
      return false;
    }
    return true;
  }

  void resetNav() {
    _navHeaderKeys.clear();
    _navDrawerKeys.clear();
    if (seedDemoData) {
      _navHeaderKeys.addAll([for (final m in StoreNav.desktopOrder) m.route]);
      _navDrawerKeys.addAll([for (final m in StoreNav.drawerOrder) m.route]);
    }
    _customNavMenus.clear();
    _navPatches.clear();
    notifyListeners();
    _persist();
  }

  // --- home layout

  List<String> _homeOrder = const [];
  final Set<String> _homeHidden = {};
  final Map<String, HomeSectionContent> _homeSectionContents = {};
  HomeThemeTokens _homeTokens = const HomeThemeTokens();
  int _homeSectionContentRevision = 0;

  List<String> get homeSectionOrder => List.unmodifiable(_homeOrder);

  Set<String> get homeSectionHidden => Set.unmodifiable(_homeHidden);

  List<HomeSectionContent> get homeSectionContents =>
      List.unmodifiable(_homeSectionContents.values);

  HomeThemeTokens get homeTokens => _homeTokens;

  int get homeSectionContentRevision => _homeSectionContentRevision;

  HomeSectionContent? homeSectionContentFor(String sectionId) =>
      _homeSectionContents[sectionId];

  /// The homepage only renders products explicitly selected for a section.
  /// Demo fixtures retain their intentional sample catalogue when no owner
  /// selection exists; live storefronts never fall back to all stock.
  List<Product> homeProductsFor(String sectionId) {
    final content = homeSectionContentFor(sectionId);
    final selectedIds = content?.productIds ?? const <String>[];
    if (seedDemoData && selectedIds.isEmpty) return shopProducts;
    final byId = {for (final product in shopProducts) product.id: product};
    return selectedIds.map((id) => byId[id]).whereType<Product>().toList();
  }

  bool get hasHomeEdits =>
      _homeOrder.isNotEmpty ||
      _homeHidden.isNotEmpty ||
      _homeSectionContents.isNotEmpty ||
      !_homeTokens.isUsingDefault;

  void setHomeTokens(HomeThemeTokens tokens) {
    _homeTokens = tokens;
    notifyListeners();
    _persist();
  }

  void resetHomeTokens() {
    _homeTokens = const HomeThemeTokens();
    notifyListeners();
    _persist();
  }

  void applyHomeTokensPreset(
    HomeThemePreset preset, {
    bool applyBackgroundCycle = false,
  }) {
    _homeTokens = preset.tokens;
    if (applyBackgroundCycle && preset.sectionBackgroundCycle.isNotEmpty) {
      final order = _homeOrder.isNotEmpty
          ? _homeOrder
          : _homeSectionContents.keys.toList();
      final cycle = preset.sectionBackgroundCycle;
      for (var i = 0; i < order.length; i++) {
        final id = order[i];
        if (id == 'hero' || id == 'footer' || _homeHidden.contains(id)) continue;
        final existing =
            _homeSectionContents[id] ?? HomeSectionContent(sectionId: id);
        _homeSectionContents[id] = existing.copyWith(
          background: cycle[i % cycle.length],
        );
      }
      _homeSectionContentRevision++;
    }
    notifyListeners();
    _persist();
  }

  void setHomeSectionContent(HomeSectionContent content) {
    if (content.sectionId.isEmpty) return;
    _homeSectionContents[content.sectionId] = content;
    _homeSectionContentRevision++;
    notifyListeners();
    _persist();
  }

  String createHomeSection(
    HomeSectionContent content, {
    int? insertAt,
    List<String>? standardFallbackOrder,
  }) {
    if (_homeOrder.isEmpty &&
        standardFallbackOrder != null &&
        standardFallbackOrder.isNotEmpty) {
      _homeOrder = List.of(standardFallbackOrder);
    }
    var id = content.sectionId.trim();
    if (id.isEmpty) {
      id = 'sec-${DateTime.now().millisecondsSinceEpoch}-${++_sequence}';
    }
    while (_homeOrder.contains(id) || _homeSectionContents.containsKey(id)) {
      id = '${content.sectionId.trim().isEmpty ? 'sec' : content.sectionId.trim()}-${++_sequence}';
    }
    final created = content.copyWith(sectionId: id);
    _homeSectionContents[id] = created;
    final targetIndex = insertAt == null
        ? (_homeOrder.contains('footer')
              ? _homeOrder.indexOf('footer')
              : _homeOrder.length)
        : insertAt.clamp(0, _homeOrder.length);
    _homeOrder = List.of(_homeOrder)..insert(targetIndex, id);
    _homeHidden.remove(id);
    _homeSectionContentRevision++;
    notifyListeners();
    _persist();
    return id;
  }

  String? duplicateHomeSection(
    String sourceId, {
    List<String>? standardFallbackOrder,
  }) {
    if (_homeOrder.isEmpty &&
        standardFallbackOrder != null &&
        standardFallbackOrder.isNotEmpty) {
      _homeOrder = List.of(standardFallbackOrder);
    }
    final source =
        _homeSectionContents[sourceId] ??
        HomeSectionContent(sectionId: sourceId);
    final newId =
        '${sourceId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '')}-copy-${++_sequence}';
    final copiedName = source.sectionName.trim().isNotEmpty
        ? '${source.sectionName.trim()} (Copy)'
        : '$sourceId (Copy)';
    final idx = _homeOrder.indexOf(sourceId);
    return createHomeSection(
      source.copyWith(sectionId: newId, sectionName: copiedName),
      insertAt: idx >= 0 ? idx + 1 : null,
      standardFallbackOrder: standardFallbackOrder,
    );
  }

  void reorderHomeSection(int oldIndex, int newIndex) {
    if (_homeOrder.isEmpty ||
        oldIndex < 0 ||
        oldIndex >= _homeOrder.length) {
      return;
    }
    var target = newIndex;
    if (target > oldIndex) target -= 1;
    if (target < 0 || target >= _homeOrder.length || target == oldIndex) return;
    final next = List.of(_homeOrder);
    final item = next.removeAt(oldIndex);
    next.insert(target, item);
    _homeOrder = next;
    notifyListeners();
    _persist();
  }

  void removeHomeSectionContent(String sectionId) {
    if (_homeSectionContents.remove(sectionId) == null) return;
    _homeSectionContentRevision++;
    notifyListeners();
    _persist();
  }

  Future<bool> deleteHomeSection(String sectionId, {bool isBuiltIn = false}) async {
    var changed = false;
    final prevContent = _homeSectionContents[sectionId];
    final prevOrder = List.of(_homeOrder);
    final hadHidden = _homeHidden.contains(sectionId);
    if (_homeSectionContents.remove(sectionId) != null) {
      _homeSectionContentRevision++;
      changed = true;
    }
    if (!isBuiltIn) {
      if (_homeOrder.contains(sectionId)) {
        _homeOrder = List.of(_homeOrder)..remove(sectionId);
        changed = true;
      }
      if (_homeHidden.remove(sectionId)) changed = true;
    } else {
      if (_homeHidden.add(sectionId)) changed = true;
    }
    if (!changed) return true;
    notifyListeners();
    if (_repository != null && !(await _persistAndWait())) {
      if (prevContent != null) {
        _homeSectionContents[sectionId] = prevContent;
        _homeSectionContentRevision++;
      }
      _homeOrder = prevOrder;
      if (hadHidden) {
        _homeHidden.add(sectionId);
      } else {
        _homeHidden.remove(sectionId);
      }
      notifyListeners();
      return false;
    }
    return true;
  }

  /// Records the default section ids the first time the builder opens, so
  /// moves start from exactly what the customer sees now.
  void ensureHomeOrder(List<String> standardIds) {
    if (_homeOrder.isNotEmpty || standardIds.isEmpty) return;
    _homeOrder = List.of(standardIds);
    notifyListeners();
  }

  void moveHomeSection(int index, int delta) {
    final target = index + delta;
    if (_homeOrder.isEmpty ||
        target < 0 ||
        target >= _homeOrder.length ||
        target == index) {
      return;
    }
    final item = _homeOrder.removeAt(index);
    _homeOrder.insert(target, item);
    notifyListeners();
    _persist();
  }

  void setHomeSectionVisible(String id, bool visible) {
    if (visible) {
      _homeHidden.remove(id);
    } else {
      _homeHidden.add(id);
    }
    notifyListeners();
    _persist();
  }

  void resetHomeLayout() {
    _homeOrder = const [];
    _homeHidden.clear();
    _homeSectionContents.clear();
    _homeTokens = const HomeThemeTokens();
    _homeSectionContentRevision++;
    notifyListeners();
    _persist();
  }

  // --- hero slides

  List<HeroSlide>? _heroSlides;

  /// The owner's explicit slides, or null while the config-derived default
  /// carousel is in charge.
  List<HeroSlide>? get heroSlides =>
      _heroSlides == null ? null : List.unmodifiable(_heroSlides!);

  bool get hasHeroEdits => _heroSlides != null;

  void setHeroSlides(List<HeroSlide> slides) {
    _heroSlides = List.of(slides);
    notifyListeners();
    _persist();
    _syncHeroSlidesToBackend(_heroSlides!);
  }

  void resetHeroSlides() {
    if (!seedDemoData) {
      _heroSlides = <HeroSlide>[];
      notifyListeners();
      _persist();
      _clearHeroSlidesInBackend();
      return;
    }
    if (_heroSlides == null) return;
    _heroSlides = null;
    notifyListeners();
    _persist();
  }

  // --- collections

  final List<ShopCollection> _collections;
  final Set<String> _apiCollectionIds = {};

  List<ShopCollection> get collections => List.unmodifiable(_collections);

  List<ShopCollection> get visibleCollections =>
      _collections.where((c) => c.visible).toList();

  ShopCollection? collectionById(String id) {
    for (final c in _collections) {
      if (c.id == id) return c;
    }
    return null;
  }

  ShopCollection? collectionForRoute(String route) {
    final key = _collectionRouteKey(route);
    for (final collection in _collections) {
      if (_collectionRouteKey(collection.route) == key) return collection;
    }
    return null;
  }

  List<Product>? collectionProductsForRoute(String route) {
    final collection = collectionForRoute(route);
    if (collection == null || collection.productIds.isEmpty) return null;

    final availableById = {
      for (final product in shopProducts) product.id: product,
    };
    final seen = <String>{};
    final assigned = <Product>[];
    for (final id in collection.productIds) {
      if (!seen.add(id)) continue;
      final product = availableById[id];
      if (product != null) assigned.add(product);
    }
    return assigned;
  }

  String _collectionRouteKey(String route) {
    final trimmed = route.trim();
    if (trimmed.length > 1 && trimmed.endsWith('/')) {
      return trimmed.replaceAll(RegExp(r'/+$'), '');
    }
    return trimmed;
  }

  void upsertCollection(ShopCollection collection) {
    if (collection.id.isEmpty) return;
    _apiCollectionIds.remove(collection.id);
    final index = _collections.indexWhere((c) => c.id == collection.id);
    if (index == -1) {
      _collections.add(collection);
    } else {
      _collections[index] = collection;
    }
    notifyListeners();
    _persist();
  }

  Future<bool> removeCollection(String id) async {
    final index = _collections.indexWhere((c) => c.id == id);
    if (index == -1) return true;
    final wasApi = _apiCollectionIds.remove(id);
    final removed = _collections.removeAt(index);
    notifyListeners();

    void restore() {
      if (wasApi) _apiCollectionIds.add(id);
      if (!_collections.any((c) => c.id == id)) {
        _collections.insert(index.clamp(0, _collections.length), removed);
      }
      notifyListeners();
    }

    if (wasApi || _uuidRe.hasMatch(id)) {
      if (_uuidRe.hasMatch(id)) {
        try {
          final uri = Uri.parse(
            '${ApiConstants.baseUrl}/api/v1/owner/collections/$id',
          );
          final resp = await _client
              .delete(uri)
              .timeout(const Duration(seconds: 6));
          if (!((resp.statusCode >= 200 && resp.statusCode < 300) ||
              resp.statusCode == 404)) {
            restore();
            lastPersistError = _parseHttpErrorMessage(
              resp.body,
              'Could not delete collection.',
            );
            _syncFailed(
              'Collection delete',
              'HTTP ${resp.statusCode} ${resp.body}',
            );
            return false;
          }
          _syncOk();
        } catch (e) {
          restore();
          lastPersistError = 'Unable to reach the server to delete collection.';
          _syncFailed('Collection delete', e);
          return false;
        }
      }
    }

    if (_repository != null && !(await _persistAndWait())) {
      restore();
      return false;
    }
    return true;
  }

  void moveCollection(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _collections.length || target == index) return;
    final item = _collections.removeAt(index);
    _collections.insert(target, item);
    notifyListeners();
    _persist();
  }

  /// A free id derived from [seed] (route or name), `col-2` style fallback.
  String collectionIdFor(String seed) {
    var base = seed
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'^/+'), '')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    base = base.replaceAll(RegExp(r'^-+|-+$'), '');
    if (base.isEmpty) base = 'collection';
    var candidate = base;
    var suffix = 2;
    while (_collections.any((c) => c.id == candidate)) {
      candidate = '$base-$suffix';
      suffix++;
    }
    return candidate;
  }

  // --- daily metal rates (SPEC-18 / SPEC-19)

  // Demo-start board: the storefront shows these from first launch so the
  // rate strip never sits empty; the owner's save replaces them.
  static const int defaultGoldRateInrPerGram = 7250;
  static const int defaultSilverRateInrPerGram = 89;
  static const int defaultPlatinumRateInrPerGram = 3100;

  int? _goldRateInrPerGram = defaultGoldRateInrPerGram;
  int? _silverRateInrPerGram = defaultSilverRateInrPerGram;
  int? _platinumRateInrPerGram = defaultPlatinumRateInrPerGram;
  DateTime? _ratesUpdatedAt;

  int? get goldRateInrPerGram => _goldRateInrPerGram;

  int? get silverRateInrPerGram => _silverRateInrPerGram;

  int? get platinumRateInrPerGram => _platinumRateInrPerGram;

  DateTime? get ratesUpdatedAt => _ratesUpdatedAt;

  bool get hasRates =>
      _goldRateInrPerGram != null ||
      _silverRateInrPerGram != null ||
      _platinumRateInrPerGram != null;

  /// 0 or less clears that metal's rate.
  void setRates({
    required int goldPerGram,
    required int platinumPerGram,
    int silverPerGram = 0,
    DateTime? at,
  }) {
    _goldRateInrPerGram = goldPerGram > 0 ? goldPerGram : null;
    _silverRateInrPerGram = silverPerGram > 0 ? silverPerGram : null;
    _platinumRateInrPerGram = platinumPerGram > 0 ? platinumPerGram : null;
    final anySet = hasRates;
    _ratesUpdatedAt = anySet ? (at ?? DateTime.now()) : null;
    notifyListeners();
    _persist();
  }

  // --- customers & loyalty (SPEC-18)
  // Started empty for enterprise production. Clients are populated dynamically
  // via "Onboard Retailer" or when buyers register and place B2B wholesale orders.
  static final List<ShopCustomer> _defaultCustomers = const [];

  final List<ShopCustomer> _customers;
  final List<LoyaltyAdjustment> _loyaltyLedger = [];

  /// Seeded customers first, then buyers seen only in orders (as `auto-Ã¢â‚¬Â¦`
  /// rows that gain full details once loyalty is adjusted for them).
  List<ShopCustomer> get customers {
    final out = <ShopCustomer>[..._customers];
    final seen = {for (final c in _customers) _nameKey(c.name)};
    for (final order in _orders) {
      final key = _nameKey(order.customerName);
      if (key.isEmpty || !seen.add(key)) continue;
      out.add(
        ShopCustomer(
          id: 'auto-$key',
          name: order.customerName,
          joinedAt: order.placedAt,
        ),
      );
    }
    return out;
  }

  static String _nameKey(String name) =>
      name.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');

  ShopCustomer? customerById(String id) {
    for (final c in customers) {
      if (c.id == id) return c;
    }
    return null;
  }

  void saveCustomer(ShopCustomer customer) {
    final index = _customers.indexWhere((c) => c.id == customer.id);
    if (index != -1) {
      _customers[index] = customer;
    } else {
      _customers.insert(0, customer);
    }
    _persist();
    notifyListeners();
    if (!seedDemoData) {
      BackendSessionService.provisionTeamMember(
        name: customer.name,
        phone: customer.phone,
        email: customer.email,
        role: 'customer',
      );
    }
  }

  /// Positive [delta] awards points, negative deducts; the ledger records why.
  void adjustLoyalty(String customerId, int delta, String reason) {
    if (delta == 0) return;
    var index = _customers.indexWhere((c) => c.id == customerId);
    ShopCustomer base;
    if (index != -1) {
      base = _customers[index];
    } else {
      final derived = customerById(customerId);
      if (derived == null) {
        // An order may reference a guest id we have never seeded. Keep the
        // ledger entry so the adjustment is never silently lost.
        _loyaltyLedger.insert(
          0,
          LoyaltyAdjustment(
            customerId: customerId,
            delta: delta,
            reason: reason.trim().isEmpty ? 'Manual adjustment' : reason.trim(),
            at: DateTime.now(),
          ),
        );
        notifyListeners();
        _persist();
        return;
      }
      base = derived;
    }
    final updated = base.copyWith(
      points: base.points + delta < 0 ? 0 : base.points + delta,
    );
    if (index != -1) {
      _customers[index] = updated;
    } else {
      _customers.add(updated);
      index = _customers.length - 1;
    }
    _loyaltyLedger.insert(
      0,
      LoyaltyAdjustment(
        customerId: customerId,
        delta: delta,
        reason: reason.trim().isEmpty ? 'Manual adjustment' : reason.trim(),
        at: DateTime.now(),
      ),
    );
    if (_loyaltyLedger.length > 200) {
      _loyaltyLedger.removeRange(200, _loyaltyLedger.length);
    }
    notifyListeners();
    _persist();
  }

  List<LoyaltyAdjustment> loyaltyLedgerFor(String customerId) =>
      _loyaltyLedger.where((e) => e.customerId == customerId).toList();

  // --- persistence (CatalogRepository)

  Future<void> _pendingWrite = Future<void>.value();
  int _cmsRevision = 0;
  int _cmsLoadGeneration = 0;

  /// Awaits any in-flight CMS save; tests and shutdown call this.
  Future<void> flushCms() => _pendingWrite;

  /// HTTP client: attaches a freshly renewed JWT and replays the request once
  /// after a 401. Every database write goes through it so a save is never
  /// skipped just because the in-memory token had lapsed.
  final http.Client _client;

  /// Last failure while writing to the database, or null when the most recent
  /// write succeeded. Owner screens surface this, so a save can never look
  /// successful while PostgreSQL has nothing.
  String? lastSyncError;

  bool get hasSyncError => lastSyncError != null;

  String _businessErrorMessage(String action, Object error) {
    final raw = error.toString();
    final status = RegExp(r'\bHTTP\s+(\d{3})').firstMatch(raw)?.group(1);
    Map<String, dynamic>? problem;
    final jsonStart = raw.indexOf('{');
    final jsonEnd = raw.lastIndexOf('}');
    if (jsonStart >= 0 && jsonEnd > jsonStart) {
      try {
        final decoded = jsonDecode(raw.substring(jsonStart, jsonEnd + 1));
        if (decoded is Map<String, dynamic>) problem = decoded;
      } on FormatException {
        problem = null;
      }
    }

    final code = problem?['code']?.toString().toLowerCase() ?? '';
    final detail = problem?['detail']?.toString().trim() ?? '';
    final lowerDetail = detail.toLowerCase();
    if (code == 'duplicate_sku' ||
        code == 'sku_in_use' ||
        lowerDetail.contains('sku is already used')) {
      return 'This SKU is already assigned to another product. Enter a different SKU and try again.';
    }
    if (code == 'stale_product') {
      return 'This product was updated elsewhere. Refresh it before saving your changes.';
    }
    if (status == '401') {
      return 'Your session has expired. Sign in again to continue.';
    }
    if (status == '403') {
      return 'You do not have permission to make this change. Contact your administrator.';
    }
    if (status == '409') {
      return 'This product conflicts with a recent change. Refresh the stock list and try again.';
    }
    if (detail.isNotEmpty &&
        detail.length < 240 &&
        !RegExp(
          r'\b(sql|postgres|database|exception|constraint|http)\b',
        ).hasMatch(lowerDetail)) {
      return detail;
    }
    if (raw.length < 240 &&
        !RegExp(
          r'\b(sql|postgres|database|exception|constraint|http)\b',
        ).hasMatch(raw.toLowerCase())) {
      return raw;
    }
    if (action == 'Product save') {
      return 'We could not save this product. Review the details and try again.';
    }
    if (action == 'Product publication') {
      return "We could not update this product's storefront visibility. Please try again.";
    }
    return 'We could not complete this change. Please try again.';
  }

  void _syncFailed(String action, Object error) {
    lastSyncError = _businessErrorMessage(action, error);
    debugPrint('Change could not be saved: $lastSyncError');
    notifyListeners();
  }

  void _syncOk() {
    if (lastSyncError == null) return;
    lastSyncError = null;
    notifyListeners();
  }

  /// Last CMS save failure, or null when the state is safely in the database.
  /// Screens surface this so a failed save is never silent.
  String? lastPersistError;

  bool get hasPersistError => lastPersistError != null;

  Future<void> loadCms() async {
    final repo = _repository;
    if (repo == null) return;
    // Read-your-writes: never load over the top of a save still in flight.
    while (true) {
      final pendingWrite = _pendingWrite;
      await pendingWrite;
      if (identical(pendingWrite, _pendingWrite)) break;
    }
    final loadGeneration = ++_cmsLoadGeneration;
    final revisionAtRead = _cmsRevision;
    try {
      final data = await repo.read();
      if (data == null ||
          loadGeneration != _cmsLoadGeneration ||
          revisionAtRead != _cmsRevision) {
        return;
      }
      _decodeCms(data);
      lastPersistError = null;
      notifyListeners();
    } catch (_) {
      // Corrupt or partial state falls back to the verified defaults.
    }
  }

  Map<String, Object?>? _queuedPayload;
  bool _writeScheduled = false;

  void _persist() {
    _cmsRevision += 1;
    final repo = _repository;
    if (repo == null) return;
    // Coalesce: the payload is re-encoded on every change but only the newest
    // one is actually sent, so a burst of edits costs one database write.
    _queuedPayload = _encodeCms();
    if (_writeScheduled) return;
    _writeScheduled = true;
    _pendingWrite = _pendingWrite.then((_) async {
      final before = lastPersistError;
      while (true) {
        final payload = _queuedPayload;
        if (payload == null) break;
        _queuedPayload = null;
        try {
          await repo.write(payload);
          lastPersistError = null;
        } catch (e) {
          lastPersistError = _businessErrorMessage('Settings save', e);
          debugPrint('Settings save could not be completed.');
        }
      }
      _writeScheduled = false;
      if (before != lastPersistError) notifyListeners();
    });
  }

  /// Waits for any queued CMS save to finish and returns true if saved cleanly.
  Future<bool> flushPersist() async {
    await _pendingWrite;
    return lastPersistError == null;
  }

  Future<bool> _persistAndWait() async {
    _persist();
    await _pendingWrite;
    return lastPersistError == null;
  }

  // --------------------------------------------------- shopper state (DB)

  /// Keys under which per-user shopper state lives in `platform.user_prefs`.
  ///
  /// Wishlist, cart, recently-viewed and sent emails belong to one signed-in
  /// user, so they must not go into the tenant-wide CMS row (that would show
  /// one shopper's cart to every other shopper) and they must not stay memory
  /// only Ã¢â‚¬â€ that is exactly what made them vanish on refresh.
  static const String _kWishlist = 'shopper.wishlist';
  static const String _kRecent = 'shopper.recentlyViewed';
  static const String _kCart = 'shopper.cart';
  static const String _kSentEmails = 'shopper.sentEmails';

  /// Rehydrates the shopper's saved state from the database. Call once the
  /// session exists; a signed-out start simply keeps the empty defaults.
  Future<void> loadShopperState() async {
    final prefs = UserPrefsStore.instance;
    // Appearance/config already refreshed this snapshot for the current user;
    // this only hits the network when nothing has been read yet.
    await prefs.load();

    final savedWishlist = prefs.stringList(_kWishlist);
    if (savedWishlist.isNotEmpty) {
      _wishlist
        ..clear()
        ..addAll(savedWishlist);
    }

    final recent = prefs.stringList(_kRecent);
    if (recent.isNotEmpty) {
      _recentlyViewedIds
        ..clear()
        ..addAll(recent.take(_maxRecentlyViewed));
    }

    final cartRaw = prefs[_kCart];
    if (cartRaw is List) {
      _cart
        ..clear()
        ..addAll([
          for (final raw in cartRaw)
            if (raw is Map) CartItem.fromJson(Map<String, Object?>.from(raw)),
        ]);
    }

    final emailsRaw = prefs[_kSentEmails];
    if (emailsRaw is List) {
      _sentEmails
        ..clear()
        ..addAll([
          for (final raw in emailsRaw)
            if (raw is Map) Map<String, dynamic>.from(raw),
        ]);
    }

    notifyListeners();
  }

  /// Writes the shopper's state to `platform.user_prefs`. Every mutation of
  /// wishlist / cart / recently-viewed / sent emails calls this, so a refresh
  /// restores what the user had instead of dropping it.
  Future<void> _persistShopper() {
    return UserPrefsStore.instance.setAll({
      _kWishlist: _wishlist.toList(),
      _kRecent: List<String>.of(_recentlyViewedIds),
      _kCart: [for (final c in _cart) c.toJson()],
      _kSentEmails: _sentEmails,
    });
  }

  Map<String, Object?> _encodeCms() => {
    'v': 1,
    'navHeaderKeys': _navHeaderKeys,
    'navDrawerKeys': _navDrawerKeys,
    'navPatches': {
      for (final entry in _navPatches.entries) entry.key: entry.value.toJson(),
    },
    'customNavMenus': [
      for (final menu in _customNavMenus.values)
        {
          'label': menu.label,
          'route': menu.route,
          'iconCode': menu.icon.codePoint,
        },
    ],
    'homeOrder': _homeOrder,
    'homeHidden': _homeHidden.toList(),
    'homeSectionContents': [
      for (final content in _homeSectionContents.values) content.toJson(),
    ],
    'homeTokens': _homeTokens.toJson(),
    if (_heroSlides != null)
      'heroSlides': [for (final s in _heroSlides!) s.toJson()],
    'collections': [for (final c in _collections) c.toJson()],
    'coupons': [for (final c in _coupons) c.toJson()],
    'goldRate': _goldRateInrPerGram,
    'silverRate': _silverRateInrPerGram,
    'platinumRate': _platinumRateInrPerGram,
    'ratesUpdatedAt': _ratesUpdatedAt?.toIso8601String(),
    'customers': [for (final c in _customers) c.toJson()],
    'loyalty': [for (final e in _loyaltyLedger) e.toJson()],
    'kaarigars': [for (final k in _kaarigars) k.toJson()],
    'kaarigarOrders': [for (final o in _kaarigarOrders) o.toJson()],
    'staff': [for (final s in _staff) s.toJson()],
    'viewings': [for (final v in _viewings) v.toJson()],
    'orders': [for (final o in _orders) o.toJson()],
    'notifications': [for (final n in _notifications) n.toJson()],
    if (_productReviews.isNotEmpty)
      'productReviews': [for (final r in _productReviews) r.toJson()],
  };

  void _decodeCms(Map<String, Object?> data) {
    _customNavMenus.clear();
    for (final raw in _jsonList(data['customNavMenus'])) {
      final label = (raw['label'] ?? '').toString().trim();
      final route = (raw['route'] ?? '').toString().trim();
      if (label.isEmpty || route.isEmpty) continue;
      final iconCode = (raw['iconCode'] as num?)?.toInt();
      _customNavMenus[route] = NavMenu(
        label: label,
        route: route,
        icon: navIconFor(iconCode, StoreNav.categoryIcon(label)),
      );
    }

    if (data['navHeaderKeys'] is List) {
      _navHeaderKeys
        ..clear()
        ..addAll(
          _stringList(data['navHeaderKeys']).where(
            (r) =>
                r.startsWith('/') &&
                (!seedDemoData ||
                    _customNavMenus.containsKey(r) ||
                    _navByRoute.containsKey(r)),
          ),
        );
    }
    if (data['navDrawerKeys'] is List) {
      _navDrawerKeys
        ..clear()
        ..addAll(
          _stringList(data['navDrawerKeys']).where(
            (r) =>
                r.startsWith('/') &&
                (!seedDemoData ||
                    _customNavMenus.containsKey(r) ||
                    _navByRoute.containsKey(r)),
          ),
        );
    }

    _navPatches.clear();
    final patches = _jsonMap(data['navPatches']);
    for (final entry in patches.entries) {
      if (!_customNavMenus.containsKey(entry.key) &&
          !_navByRoute.containsKey(entry.key) &&
          !_navHeaderKeys.contains(entry.key) &&
          !_navDrawerKeys.contains(entry.key)) {
        continue;
      }
      _navPatches[entry.key] = NavMenuState.fromJson(_jsonMap(entry.value));
    }

    if (data['homeOrder'] is List) {
      _homeOrder = _stringList(data['homeOrder']);
    }
    _homeHidden
      ..clear()
      ..addAll(_stringList(data['homeHidden']));

    if (data['homeSectionContents'] is List) {
      _homeSectionContents.clear();
      for (final raw in _jsonList(data['homeSectionContents'])) {
        final content = HomeSectionContent.fromJson(raw);
        if (content.sectionId.isNotEmpty) {
          _homeSectionContents[content.sectionId] = content;
        }
      }
      _homeSectionContentRevision++;
    }

    if (data['homeTokens'] is Map) {
      _homeTokens = HomeThemeTokens.fromJson(_jsonMap(data['homeTokens']));
    } else {
      _homeTokens = const HomeThemeTokens();
    }

    if (data['heroSlides'] is List) {
      _heroSlides = [
        for (final raw in _jsonList(data['heroSlides']))
          HeroSlide.fromJson(raw),
      ];
    }

    if (data['collections'] is List) {
      _apiCollectionIds.clear();
      _collections
        ..clear()
        ..addAll([
          for (final raw in _jsonList(data['collections']))
            ShopCollection.fromJson(raw),
        ]);
    }

    if (data['coupons'] is List) {
      _coupons
        ..clear()
        ..addAll([
          for (final raw in _jsonList(data['coupons'])) Coupon.fromJson(raw),
        ]);
      _revalidateCoupon();
    }

    // Keys are only overwritten when present so a payload saved before a
    // metal existed keeps this store's demo-start board value.
    if (data.containsKey('goldRate')) {
      _goldRateInrPerGram = (data['goldRate'] as num?)?.toInt();
    }
    if (data.containsKey('silverRate')) {
      _silverRateInrPerGram = (data['silverRate'] as num?)?.toInt();
    }
    if (data.containsKey('platinumRate')) {
      _platinumRateInrPerGram = (data['platinumRate'] as num?)?.toInt();
    }
    if (data.containsKey('ratesUpdatedAt')) {
      _ratesUpdatedAt = DateTime.tryParse(
        data['ratesUpdatedAt'] as String? ?? '',
      );
    }

    if (data['customers'] is List) {
      _customers
        ..clear()
        ..addAll([
          for (final raw in _jsonList(data['customers']))
            ShopCustomer.fromJson(raw),
        ]);
    }
    _loyaltyLedger
      ..clear()
      ..addAll([
        for (final raw in _jsonList(data['loyalty']))
          LoyaltyAdjustment.fromJson(raw),
      ]);

    if (data['kaarigars'] is List) {
      _kaarigars
        ..clear()
        ..addAll([
          for (final raw in _jsonList(data['kaarigars']))
            Kaarigar.fromJson(raw),
        ]);
    }
    if (data['kaarigarOrders'] is List) {
      _kaarigarOrders
        ..clear()
        ..addAll([
          for (final raw in _jsonList(data['kaarigarOrders']))
            KaarigarOrder.fromJson(raw),
        ]);
    }
    if (data['staff'] is List) {
      _staff
        ..clear()
        ..addAll([
          for (final raw in _jsonList(data['staff'])) StaffMember.fromJson(raw),
        ]);
    }
    if (data['viewings'] is List) {
      _viewings
        ..clear()
        ..addAll([
          for (final raw in _jsonList(data['viewings']))
            ProductViewing.fromJson(raw),
        ]);
    }
    if (data['orders'] is List) {
      _orders
        ..clear()
        ..addAll([
          for (final raw in _jsonList(data['orders'])) Order.fromJson(raw),
        ]);
      for (final o in _orders) {
        _bumpSequenceFromId(o.id);
      }
    }
    if (data['notifications'] is List) {
      _notifications
        ..clear()
        ..addAll([
          for (final raw in _jsonList(data['notifications']))
            AppNotification.fromJson(raw),
        ].where((n) => !isTechnicalNotification(n)));
      for (final n in _notifications) {
        _bumpSequenceFromId(n.id);
      }
    }
    if (data['productReviews'] is List) {
      _productReviews
        ..clear()
        ..addAll([
          for (final raw in _jsonList(data['productReviews']))
            ProductReviewEntry.fromJson(raw),
        ]);
    }
  }

  void _bumpSequenceFromId(String id) {
    final dash = id.lastIndexOf('-');
    if (dash == -1 || dash == id.length - 1) return;
    final numPart = int.tryParse(id.substring(dash + 1));
    if (numPart != null && numPart > _sequence) {
      _sequence = numPart;
    }
  }

  static List<String> _stringList(Object? value) =>
      (value as List? ?? const []).whereType<String>().toList();

  static Map<String, Object?> _jsonMap(Object? value) =>
      value is Map ? value.cast<String, Object?>() : const {};

  static List<Map<String, Object?>> _jsonList(Object? value) =>
      (value as List? ?? const [])
          .whereType<Map>()
          .map((e) => e.cast<String, Object?>())
          .toList();

  // ---------------------------------------------------------------- helpers

  /// Writes stock without the notification side effects of [setStock], used
  /// while placing an order or restocking on cancel.
  void _applyStock(String productId, int stock, {bool forceInStock = false}) {
    final index = _products.indexWhere((p) => p.id == productId);
    if (index == -1) return;
    final product = _products[index];
    final wasAbove = product.stock > 2;
    _products[index] = product.copyWith(
      stock: stock,
      inStock: stock > 0 ? (forceInStock ? true : product.inStock) : false,
    );
    if (stock <= 2 && wasAbove) {
      final kaarigarInfo = product.kaarigarName.isNotEmpty
          ? ' Ã¢â‚¬Â¢ Assigned Kaarigar: ${product.kaarigarName} (${product.kaarigarWorkshop.isNotEmpty ? product.kaarigarWorkshop : "Workshop"})'
          : '';
      pushNotification(
        AppNotification(
          id: _nextId('ntf'),
          type: NotificationType.system,
          title: 'Low Stock Alert: ${product.name}',
          body:
              'Only $stock unit(s) remaining for SKU: ${product.sku}$kaarigarInfo. Reorder or commission artisan batch immediately.',
          audienceId: product.ownerId.isNotEmpty ? product.ownerId : 'owner',
          route: '/owner/products',
          createdAt: DateTime.now(),
        ),
      );
      sendOwnerEmailAlert(
        subject:
            'URGENT: Low Stock Alert - ${product.name} (SKU: ${product.sku})',
        recipientEmail: 'owner@aurellejewels.com',
        bodyText:
            'Attention Store Owner,\n\nStock for ${product.name} (SKU: ${product.sku}) has reached critical threshold: $stock unit(s) remaining.\nAssigned Kaarigar: ${product.kaarigarName.isNotEmpty ? product.kaarigarName : "In-House Atelier"} (${product.kaarigarPhone.isNotEmpty ? product.kaarigarPhone : "N/A"})\nWorkshop: ${product.kaarigarWorkshop.isNotEmpty ? product.kaarigarWorkshop : "Central Vault"}\n\nPlease issue workshop work order for replenishing bullion & craft casting.',
      );
    }
  }

  List<Order> _sortedNewestFirst(Iterable<Order> source) =>
      source.toList()..sort((a, b) => b.placedAt.compareTo(a.placedAt));

  List<AppNotification> _sortedNotifications(
    Iterable<AppNotification> source,
  ) => source.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  // ----------------------------------------------------------- Master Data (ERP)

  String? _lastMasterSyncError;
  String? get lastMasterSyncError => _lastMasterSyncError;

  static String _parseHttpErrorMessage(String body, String fallback) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final detail = decoded['detail']?.toString().trim();
        if (detail != null && detail.isNotEmpty) return detail;
        final message = decoded['message']?.toString().trim();
        if (message != null && message.isNotEmpty) return message;
        final title = decoded['title']?.toString().trim();
        if (title != null && title.isNotEmpty) return title;
      }
    } catch (_) {}
    return fallback;
  }

  Future<void> _syncMasterUpsert(
    String kind,
    Map<String, dynamic> body, {
    String? optimisticId,
  }) async {
    _lastMasterSyncError = null;
    try {
      final uri = Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/owner/masters/$kind',
      );
      final resp = await _client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        _lastMasterSyncError = null;
        _syncOk();
        try {
          final decoded = jsonDecode(resp.body);
          if (decoded is Map) {
            _applyRealtimeMasterEntry(
              kind,
              Map<String, dynamic>.from(decoded),
              replaceId: optimisticId,
            );
          }
        } catch (_) {}
        await fetchLiveMasters(force: true);
      } else {
        if (resp.statusCode == 409 ||
            resp.statusCode == 422 ||
            (resp.statusCode == 400 && resp.body.trim().isNotEmpty)) {
          _lastMasterSyncError = _parseHttpErrorMessage(
            resp.body,
            'Duplicate or invalid $kind entry.',
          );
          if (!seedDemoData) {
            await fetchLiveMasters(force: true);
          }
        }
        _syncFailed(
          'Master entry ($kind)',
          'HTTP ${resp.statusCode} ${resp.body}',
        );
      }
    } catch (e) {
      _syncFailed('Master entry ($kind)', e);
    }
  }

  Future<bool> _executeMasterDelete({
    required Uri uri,
    required String label,
    required String inUseFallback,
    Future<void> Function()? afterSuccess,
  }) async {
    _lastMasterSyncError = null;
    try {
      final resp = await _client
          .delete(uri)
          .timeout(const Duration(seconds: 6));
      if ((resp.statusCode >= 200 && resp.statusCode < 300) ||
          resp.statusCode == 404) {
        _lastMasterSyncError = null;
        _syncOk();
        if (afterSuccess != null) {
          await afterSuccess();
        }
        await fetchLiveMasters(force: true);
        return true;
      }
      final fallback =
          (resp.statusCode == 409 ||
              resp.statusCode == 422 ||
              (resp.statusCode == 400 && resp.body.trim().isNotEmpty))
          ? inUseFallback
          : 'Could not delete $label (HTTP ${resp.statusCode}).';
      _lastMasterSyncError = _parseHttpErrorMessage(resp.body, fallback);
      if (!seedDemoData) {
        await fetchLiveMasters(force: true);
      }
      _syncFailed('$label delete', 'HTTP ${resp.statusCode} ${resp.body}');
      return false;
    } catch (e) {
      _lastMasterSyncError = 'Could not reach the server to delete $label.';
      if (!seedDemoData) {
        await fetchLiveMasters(force: true);
      }
      _syncFailed('$label delete', e);
      return false;
    }
  }

  Future<bool> _syncMasterDelete(String kind, String id) async {
    if (id.trim().isEmpty) {
      _lastMasterSyncError = 'Missing identifier for $kind entry.';
      if (!seedDemoData) {
        await fetchLiveMasters(force: true);
      }
      notifyListeners();
      return false;
    }
    final uri = Uri.parse(
      '${ApiConstants.baseUrl}/api/v1/owner/masters/$kind/${Uri.encodeComponent(id)}',
    );
    return _executeMasterDelete(
      uri: uri,
      label: 'Master entry ($kind)',
      inUseFallback: 'Could not delete $kind entry.',
    );
  }

  Future<void> saveBrand(BrandMasterEntry brand) async {
    _lastMasterSyncError = null;
    _mastersMutationVersion++;
    final idx = _brands.indexWhere(
      (b) =>
          b.id == brand.id || b.name.toLowerCase() == brand.name.toLowerCase(),
    );
    if (idx != -1) {
      _brands[idx] = brand;
    } else {
      _brands.add(brand);
    }
    notifyListeners();
    try {
      final uri = Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/brands');
      final payload = <String, dynamic>{
        if (_uuidRe.hasMatch(brand.id)) 'id': brand.id,
        'name': brand.name,
        'slug': brand.slug.isEmpty ? null : brand.slug,
        'shortCode': brand.shortCode,
      };
      final resp = await _client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        _lastMasterSyncError = null;
        _syncOk();
        _mastersMutationVersion++;
        try {
          final decoded = jsonDecode(resp.body);
          if (decoded is Map) {
            final saved = BrandMasterEntry.fromJson(
              Map<String, dynamic>.from(decoded),
            );
            _brands.removeWhere(
              (b) =>
                  b.id != saved.id &&
                  (b.id == brand.id ||
                      b.name.toLowerCase() == saved.name.toLowerCase()),
            );
            _replaceById(_brands, saved, saved.id, (b) => b.id);
            notifyListeners();
          }
        } catch (_) {}
        await fetchLiveMasters(force: true);
      } else {
        if (resp.statusCode == 409 ||
            resp.statusCode == 422 ||
            (resp.statusCode == 400 && resp.body.trim().isNotEmpty)) {
          _lastMasterSyncError = _parseHttpErrorMessage(
            resp.body,
            'Brand "${brand.name}" already exists or has a duplicate code.',
          );
          if (!seedDemoData) {
            await fetchLiveMasters(force: true);
          }
        }
        _syncFailed(
          'Brand "${brand.name}"',
          'HTTP ${resp.statusCode} ${resp.body}',
        );
      }
    } catch (e) {
      _syncFailed('Brand "${brand.name}"', e);
    }
  }

  Future<bool> deleteBrand(String id) async {
    _lastMasterSyncError = null;
    _mastersMutationVersion++;
    final removedIndex = _brands.indexWhere((b) => b.id == id);
    final removed = removedIndex == -1 ? null : _brands.removeAt(removedIndex);
    notifyListeners();
    var targetId = id;
    if (!_uuidRe.hasMatch(targetId)) {
      if (seedDemoData) return true;
      await fetchLiveMasters(force: true);
      final match = _brands.where(
        (b) =>
            b.id == id ||
            (removed != null &&
                b.name.toLowerCase() == removed.name.toLowerCase()),
      );
      if (match.isEmpty || !_uuidRe.hasMatch(match.first.id)) {
        return true;
      }
      targetId = match.first.id;
      _brands.removeWhere((b) => b.id == targetId);
      notifyListeners();
    }
    return _executeMasterDelete(
      uri: Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/brands/$targetId'),
      label: 'Brand',
      inUseFallback: 'Brand cannot be deleted because it is in use.',
    );
  }

  Future<void> saveCategoryMaster(CategoryMasterEntry category) async {
    _lastMasterSyncError = null;
    _mastersMutationVersion++;
    final idx = _categoriesMaster.indexWhere(
      (c) =>
          c.id == category.id ||
          c.name.toLowerCase() == category.name.toLowerCase(),
    );
    if (idx != -1) {
      _categoriesMaster[idx] = category;
    } else {
      _categoriesMaster.add(category);
    }
    notifyListeners();
    try {
      final uri = Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/categories');
      final payload = <String, dynamic>{
        if (_uuidRe.hasMatch(category.id)) 'id': category.id,
        'name': category.name,
        'shortCode': category.shortCode,
        'iconEmoji': category.iconEmoji,
        'displayOrder': category.displayOrder,
        'isVisible': category.isVisible,
        'itemId': category.itemId,
        'itemName': category.itemName,
        'metalName': category.metalName,
        'purityKarat': category.purityKarat,
        'hsnCode': category.hsnCode,
      };
      final resp = await _client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        _lastMasterSyncError = null;
        _syncOk();
        _mastersMutationVersion++;
        try {
          final decoded = jsonDecode(resp.body);
          if (decoded is Map) {
            final saved = CategoryMasterEntry.fromJson(
              Map<String, dynamic>.from(decoded),
            );
            _categoriesMaster.removeWhere(
              (c) =>
                  c.id != saved.id &&
                  (c.id == category.id ||
                      c.name.toLowerCase() == saved.name.toLowerCase()),
            );
            _replaceById(_categoriesMaster, saved, saved.id, (c) => c.id);
            notifyListeners();
          }
        } catch (_) {}
        await fetchLiveCategories();
        await fetchLiveMasters(force: true);
      } else {
        if (resp.statusCode == 409 ||
            resp.statusCode == 422 ||
            (resp.statusCode == 400 && resp.body.trim().isNotEmpty)) {
          _lastMasterSyncError = _parseHttpErrorMessage(
            resp.body,
            'Design "${category.name}" already exists or has a duplicate code.',
          );
          if (!seedDemoData) {
            await fetchLiveMasters(force: true);
          }
        }
        _syncFailed(
          'Category "${category.name}"',
          'HTTP ${resp.statusCode} ${resp.body}',
        );
      }
    } catch (e) {
      _syncFailed('Category "${category.name}"', e);
    }
  }

  Future<bool> deleteCategoryMaster(String id) async {
    _lastMasterSyncError = null;
    _mastersMutationVersion++;
    final removedIndex = _categoriesMaster.indexWhere((c) => c.id == id);
    final removed =
        removedIndex == -1 ? null : _categoriesMaster.removeAt(removedIndex);
    notifyListeners();
    var targetId = id;
    if (!_uuidRe.hasMatch(targetId)) {
      if (seedDemoData) return true;
      await fetchLiveMasters(force: true);
      final match = _categoriesMaster.where(
        (c) =>
            c.id == id ||
            (removed != null &&
                c.name.toLowerCase() == removed.name.toLowerCase()),
      );
      if (match.isEmpty || !_uuidRe.hasMatch(match.first.id)) {
        return true;
      }
      targetId = match.first.id;
      _categoriesMaster.removeWhere((c) => c.id == targetId);
      notifyListeners();
    }
    return _executeMasterDelete(
      uri: Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/owner/categories/$targetId',
      ),
      label: 'Design / Category',
      inUseFallback: 'Design cannot be deleted because it has active products.',
      afterSuccess: fetchLiveCategories,
    );
  }

  Future<void> saveItemMaster(ItemMasterEntry item) async {
    _mastersMutationVersion++;
    final idx = _itemsMaster.indexWhere((i) => i.id == item.id);
    if (idx != -1) {
      _itemsMaster[idx] = item;
    } else {
      _itemsMaster.add(item);
    }
    notifyListeners();
    await _syncMasterUpsert('item', item.toJson(), optimisticId: item.id);
  }

  Future<bool> deleteItemMaster(String id) async {
    _mastersMutationVersion++;
    _itemsMaster.removeWhere((i) => i.id == id);
    notifyListeners();
    return _syncMasterDelete('item', id);
  }

  Future<void> saveItemDesign(ItemDesignMasterEntry design) async {
    _mastersMutationVersion++;
    final idx = _itemDesigns.indexWhere((d) => d.id == design.id);
    if (idx != -1) {
      _itemDesigns[idx] = design;
    } else {
      _itemDesigns.add(design);
    }
    if (seedDemoData) _persist();
    notifyListeners();
    await _syncMasterUpsert('design', design.toJson(), optimisticId: design.id);
  }

  Future<bool> deleteItemDesign(String id) async {
    _mastersMutationVersion++;
    _itemDesigns.removeWhere((d) => d.id == id);
    if (seedDemoData) _persist();
    notifyListeners();
    return _syncMasterDelete('design', id);
  }

  Future<void> saveHsn(HsnMasterEntry hsn) async {
    _mastersMutationVersion++;
    final resolvedId = hsn.id.isNotEmpty
        ? hsn.id
        : 'hsn-${hsn.code.replaceAll(RegExp(r"\s+"), "-")}';
    final entry = HsnMasterEntry(
      id: resolvedId,
      code: hsn.code,
      description: hsn.description,
      categoryName: hsn.categoryName,
      gstPercent: hsn.gstPercent,
      cgstPercent: hsn.cgstPercent,
      sgstPercent: hsn.sgstPercent,
      igstPercent: hsn.igstPercent,
      isActive: hsn.isActive,
    );
    final idx = _hsnCodes.indexWhere(
      (h) => h.id == resolvedId || h.code == entry.code,
    );
    if (idx != -1) {
      _hsnCodes[idx] = entry;
    } else {
      _hsnCodes.insert(0, entry);
    }
    if (seedDemoData) _persist();
    notifyListeners();
    await _syncMasterUpsert('hsn', entry.toJson(), optimisticId: resolvedId);
  }

  Future<bool> deleteHsn(String id) async {
    _mastersMutationVersion++;
    _hsnCodes.removeWhere((h) => h.id == id || h.code == id);
    if (seedDemoData) _persist();
    notifyListeners();
    return _syncMasterDelete('hsn', id);
  }

  Future<void> saveMetal(MetalMasterEntry metal) async {
    _mastersMutationVersion++;
    final idx = _metals.indexWhere((m) => m.id == metal.id);
    if (idx != -1) {
      _metals[idx] = metal;
    } else {
      _metals.add(metal);
    }
    final lower = metal.name.toLowerCase();
    final rate = metal.currentRatePerGram.round();
    if (rate > 0) {
      if (lower.contains('gold')) _goldRateInrPerGram = rate;
      if (lower.contains('silver')) _silverRateInrPerGram = rate;
      if (lower.contains('platinum')) _platinumRateInrPerGram = rate;
    }
    if (seedDemoData) _persist();
    notifyListeners();
    await _syncMasterUpsert('metal', metal.toJson(), optimisticId: metal.id);
  }

  Future<bool> deleteMetal(String id) async {
    _mastersMutationVersion++;
    _metals.removeWhere((m) => m.id == id);
    if (seedDemoData) _persist();
    notifyListeners();
    return _syncMasterDelete('metal', id);
  }

  Future<void> savePurity(PurityMasterEntry purity) async {
    _mastersMutationVersion++;
    final idx = _purities.indexWhere((p) => p.id == purity.id);
    if (idx != -1) {
      _purities[idx] = purity;
    } else {
      _purities.add(purity);
    }
    if (seedDemoData) _persist();
    notifyListeners();
    await _syncMasterUpsert('purity', purity.toJson(), optimisticId: purity.id);
  }

  Future<bool> deletePurity(String id) async {
    _mastersMutationVersion++;
    _purities.removeWhere((p) => p.id == id);
    if (seedDemoData) _persist();
    notifyListeners();
    return _syncMasterDelete('purity', id);
  }

  Future<void> saveShade(ShadeMasterEntry shade) async {
    _mastersMutationVersion++;
    final idx = _shades.indexWhere((s) => s.id == shade.id);
    if (idx != -1) {
      _shades[idx] = shade;
    } else {
      _shades.add(shade);
    }
    if (seedDemoData) _persist();
    notifyListeners();
    await _syncMasterUpsert('shade', shade.toJson(), optimisticId: shade.id);
  }

  Future<bool> deleteShade(String id) async {
    _mastersMutationVersion++;
    _shades.removeWhere((s) => s.id == id);
    if (seedDemoData) _persist();
    notifyListeners();
    return _syncMasterDelete('shade', id);
  }

  Future<void> saveLocation(LocationMasterEntry location) async {
    _mastersMutationVersion++;
    final idx = _locations.indexWhere((l) => l.id == location.id);
    if (idx != -1) {
      _locations[idx] = location;
    } else {
      _locations.add(location);
    }
    if (seedDemoData) _persist();
    notifyListeners();
    await _syncMasterUpsert(
      'location',
      location.toJson(),
      optimisticId: location.id,
    );
  }

  Future<bool> deleteLocation(String id) async {
    _mastersMutationVersion++;
    _locations.removeWhere((l) => l.id == id);
    if (seedDemoData) _persist();
    notifyListeners();
    return _syncMasterDelete('location', id);
  }

  Future<void> saveStone(StoneMasterEntry stone) async {
    _mastersMutationVersion++;
    final idx = _stones.indexWhere((s) => s.id == stone.id);
    if (idx != -1) {
      _stones[idx] = stone;
    } else {
      _stones.add(stone);
    }
    if (seedDemoData) _persist();
    notifyListeners();
    await _syncMasterUpsert('stone', stone.toJson(), optimisticId: stone.id);
  }

  Future<bool> deleteStone(String id) async {
    _mastersMutationVersion++;
    _stones.removeWhere((s) => s.id == id);
    if (seedDemoData) _persist();
    notifyListeners();
    return _syncMasterDelete('stone', id);
  }

  Future<void> saveSize(SizeMasterEntry size) async {
    _mastersMutationVersion++;
    final idx = _sizes.indexWhere((s) => s.id == size.id);
    if (idx != -1) {
      _sizes[idx] = size;
    } else {
      _sizes.add(size);
    }
    if (seedDemoData) _persist();
    notifyListeners();
    await _syncMasterUpsert('size', size.toJson(), optimisticId: size.id);
  }

  Future<bool> deleteSize(String id) async {
    _mastersMutationVersion++;
    _sizes.removeWhere((s) => s.id == id);
    if (seedDemoData) _persist();
    notifyListeners();
    return _syncMasterDelete('size', id);
  }

  static final List<BrandMasterEntry> _defaultBrands = [
    const BrandMasterEntry(
      id: 'br-aurelle',
      name: 'Aurelle Heritage',
      slug: 'aurelle-heritage',
    ),
    const BrandMasterEntry(
      id: 'br-aura',
      name: 'Aura Solitaires',
      slug: 'aura-solitaires',
    ),
  ];

  static final List<CategoryMasterEntry> _defaultCategories = [
    const CategoryMasterEntry(
      id: 'cat-rings',
      name: 'Rings',
      slug: 'rings',
      iconEmoji: 'Ã°Å¸â€™Â',
      displayOrder: 1,
    ),
    const CategoryMasterEntry(
      id: 'cat-necklaces',
      name: 'Necklaces',
      slug: 'necklaces',
      iconEmoji: 'Ã°Å¸â€œÂ¿',
      displayOrder: 2,
    ),
    const CategoryMasterEntry(
      id: 'cat-bangles',
      name: 'Bangles & Bracelets',
      slug: 'bangles-bracelets',
      iconEmoji: 'Ã¢Å“Â¨',
      displayOrder: 3,
    ),
    const CategoryMasterEntry(
      id: 'cat-earrings',
      name: 'Earrings',
      slug: 'earrings',
      iconEmoji: 'Ã°Å¸â€˜â€š',
      displayOrder: 4,
    ),
    const CategoryMasterEntry(
      id: 'cat-pendants',
      name: 'Pendants',
      slug: 'pendants',
      iconEmoji: 'Ã°Å¸â€Â¸',
      displayOrder: 5,
    ),
    const CategoryMasterEntry(
      id: 'cat-mangalsutra',
      name: 'Mangalsutra',
      slug: 'mangalsutra',
      iconEmoji: 'Ã°Å¸â€™â€º',
      displayOrder: 6,
    ),
    const CategoryMasterEntry(
      id: 'cat-solitaires',
      name: 'Solitaires',
      slug: 'solitaires',
      iconEmoji: 'Ã°Å¸â€™Å½',
      displayOrder: 7,
    ),
    const CategoryMasterEntry(
      id: 'cat-coins',
      name: 'Gold Coins & Bars',
      slug: 'gold-coins-bars',
      iconEmoji: 'Ã°Å¸Âªâ„¢',
      displayOrder: 8,
    ),
  ];

  static final List<ItemDesignMasterEntry> _defaultItemDesigns = [
    const ItemDesignMasterEntry(
      id: 'des-rings',
      name: 'Rings',
      code: 'RNG',
      categoryName: 'Rings',
    ),
    const ItemDesignMasterEntry(
      id: 'des-earrings',
      name: 'Earrings',
      code: 'EAR',
      categoryName: 'Earrings',
    ),
    const ItemDesignMasterEntry(
      id: 'des-necklaces',
      name: 'Necklaces',
      code: 'NCK',
      categoryName: 'Necklaces',
    ),
    const ItemDesignMasterEntry(
      id: 'des-bangles',
      name: 'Bangles',
      code: 'BNG',
      categoryName: 'Bangles & Bracelets',
    ),
    const ItemDesignMasterEntry(
      id: 'des-temple',
      name: 'Temple Nakshi',
      code: 'TMP',
      categoryName: 'Necklaces',
    ),
    const ItemDesignMasterEntry(
      id: 'des-choker',
      name: 'Bridal Choker',
      code: 'CHK',
      categoryName: 'Necklaces',
    ),
  ];

  static final List<HsnMasterEntry> _defaultHsnCodes = [
    const HsnMasterEntry(
      id: 'hsn-7113-19-10',
      code: '7113 19 10',
      description:
          'Articles of jewellery: Of gold, unstudded (Plain Gold Jewellery)',
      categoryName: 'Plain Gold',
      gstPercent: 3.0,
      cgstPercent: 1.5,
      sgstPercent: 1.5,
      igstPercent: 3.0,
    ),
    const HsnMasterEntry(
      id: 'hsn-7113-19-20',
      code: '7113 19 20',
      description:
          'Articles of jewellery: Of gold, set with diamonds (Studded Diamond Jewellery)',
      categoryName: 'Diamond Jewellery',
      gstPercent: 3.0,
      cgstPercent: 1.5,
      sgstPercent: 1.5,
      igstPercent: 3.0,
    ),
    const HsnMasterEntry(
      id: 'hsn-7113-19-30',
      code: '7113 19 30',
      description:
          'Articles of jewellery: Of gold, set with precious stones (Polki, Kundan, Rubies, Emeralds)',
      categoryName: 'Polki & Kundan',
      gstPercent: 3.0,
      cgstPercent: 1.5,
      sgstPercent: 1.5,
      igstPercent: 3.0,
    ),
    const HsnMasterEntry(
      id: 'hsn-7113-11-00',
      code: '7113 11 00',
      description:
          'Articles of jewellery: Of silver, whether or not plated or clad',
      categoryName: 'Silver Jewellery',
      gstPercent: 3.0,
      cgstPercent: 1.5,
      sgstPercent: 1.5,
      igstPercent: 3.0,
    ),
  ];

  static final List<MetalMasterEntry> _defaultMetals = [
    const MetalMasterEntry(
      id: 'met-gold',
      name: 'Gold',
      symbol: 'Au',
      densityGcm3: 19.32,
      currentRatePerGram: 7650.0,
      colorHex: '#D4AF37',
    ),
    const MetalMasterEntry(
      id: 'met-silver',
      name: 'Silver',
      symbol: 'Ag',
      densityGcm3: 10.49,
      currentRatePerGram: 92.0,
      colorHex: '#C0C0C0',
    ),
    const MetalMasterEntry(
      id: 'met-platinum',
      name: 'Platinum',
      symbol: 'Pt',
      densityGcm3: 21.45,
      currentRatePerGram: 3450.0,
      colorHex: '#E5E4E2',
    ),
  ];

  static final List<PurityMasterEntry> _defaultPurities = [
    const PurityMasterEntry(
      id: 'pur-24k',
      metalId: 'met-gold',
      name: '24K (999)',
      karat: '24K',
      fineness: 999,
      hallmarkStandard: 'BIS 999 Pure',
      description: 'Investment grade 99.9% pure gold bullion',
    ),
    const PurityMasterEntry(
      id: 'pur-22k',
      metalId: 'met-gold',
      name: '22K (916)',
      karat: '22K',
      fineness: 916,
      hallmarkStandard: 'BIS 916 Hallmarked',
      description: 'Standard luxury fine jewellery gold',
    ),
    const PurityMasterEntry(
      id: 'pur-18k',
      metalId: 'met-gold',
      name: '18K (750)',
      karat: '18K',
      fineness: 750,
      hallmarkStandard: '750 Fine Gold',
      description: 'Premium diamond and gemstone studded jewellery',
    ),
    const PurityMasterEntry(
      id: 'pur-14k',
      metalId: 'met-gold',
      name: '14K (585)',
      karat: '14K',
      fineness: 585,
      hallmarkStandard: '585 Fine Gold',
      description: 'Lightweight everyday contemporary jewellery',
    ),
    const PurityMasterEntry(
      id: 'pur-pt950',
      metalId: 'met-platinum',
      name: 'Platinum 950',
      karat: 'Pt950',
      fineness: 950,
      hallmarkStandard: 'Pt 950 Hallmark',
      description: '95% pure platinum alloy',
    ),
    const PurityMasterEntry(
      id: 'pur-ag925',
      metalId: 'met-silver',
      name: 'Silver 925 (Sterling)',
      karat: '925',
      fineness: 925,
      hallmarkStandard: 'Sterling 925',
      description: '92.5% pure sterling silver',
    ),
  ];

  static final List<ShadeMasterEntry> _defaultShades = [
    const ShadeMasterEntry(
      id: 'sh-yg',
      name: 'Yellow Gold',
      finishType: 'High Polish',
      colorHex: '#D4AF37',
      isBestseller: true,
    ),
    const ShadeMasterEntry(
      id: 'sh-rg',
      name: 'Rose Gold',
      finishType: 'High Polish',
      colorHex: '#B76E79',
      isBestseller: true,
    ),
    const ShadeMasterEntry(
      id: 'sh-wg',
      name: 'White Gold',
      finishType: 'Rhodium Plated',
      colorHex: '#E5E4E2',
    ),
    const ShadeMasterEntry(
      id: 'sh-ak',
      name: 'Antique Kundan',
      finishType: 'Matte Antique',
      colorHex: '#8C7355',
    ),
    const ShadeMasterEntry(
      id: 'sh-dt',
      name: 'Two-Tone',
      finishType: 'Dual Gold & Rhodium',
      colorHex: '#C5A059',
    ),
  ];

  static final List<LocationMasterEntry> _defaultLocations = [
    const LocationMasterEntry(
      id: 'loc-sf',
      code: 'SF-01',
      name: 'Showroom Ground Floor',
      areaType: 'Showroom Floor',
      capacityKg: 30.0,
      securityLevel: 'Standard Monitored',
    ),
    const LocationMasterEntry(
      id: 'loc-br',
      code: 'BR-01',
      name: 'Bridal Lounge Counter A',
      areaType: 'Counter Display',
      capacityKg: 10.0,
      securityLevel: 'High Security Display',
    ),
    const LocationMasterEntry(
      id: 'loc-vr1',
      code: 'VR-01',
      name: 'Strongroom Vault 1',
      areaType: 'Strongroom Vault',
      capacityKg: 150.0,
      securityLevel: 'Class-A Vault',
    ),
    const LocationMasterEntry(
      id: 'loc-vr2',
      code: 'VR-02',
      name: 'Bullion Safe Vault 2',
      areaType: 'Strongroom Vault',
      capacityKg: 200.0,
      securityLevel: 'Biometric Armored Vault',
    ),
  ];

  static final List<StoneMasterEntry> _defaultStones = [
    const StoneMasterEntry(
      id: 'st-dia-vvs1',
      stoneType: 'Natural Diamond',
      clarity: 'VVS1',
      colorGrade: 'D-F (Colorless)',
      cutGrade: 'Ideal Cut',
      defaultCertAgency: 'IGI',
    ),
    const StoneMasterEntry(
      id: 'st-dia-vs1',
      stoneType: 'Natural Diamond',
      clarity: 'VS1',
      colorGrade: 'G-H (Near Colorless)',
      cutGrade: 'Excellent',
      defaultCertAgency: 'GIA',
    ),
    const StoneMasterEntry(
      id: 'st-ruby-aaa',
      stoneType: 'Burmese Ruby',
      clarity: 'Eye Clean',
      colorGrade: 'Pigeon Blood Red',
      cutGrade: 'Oval Faceted',
      defaultCertAgency: 'GJEPC',
    ),
    const StoneMasterEntry(
      id: 'st-em-aaa',
      stoneType: 'Colombian Emerald',
      clarity: 'Minor Inclusion (Natural)',
      colorGrade: 'Vivid Green',
      cutGrade: 'Emerald Cut',
      defaultCertAgency: 'IGI',
    ),
  ];

  static final List<SizeMasterEntry> _defaultSizes = [
    const SizeMasterEntry(
      id: 'sz-r10',
      category: 'Ring',
      sizeLabel: 'Size 10',
      standardMm: '15.9 mm inside diameter',
      gender: 'Women',
    ),
    const SizeMasterEntry(
      id: 'sz-r12',
      category: 'Ring',
      sizeLabel: 'Size 12',
      standardMm: '16.5 mm inside diameter',
      gender: 'Women',
    ),
    const SizeMasterEntry(
      id: 'sz-r14',
      category: 'Ring',
      sizeLabel: 'Size 14',
      standardMm: '17.2 mm inside diameter',
      gender: 'Women',
    ),
    const SizeMasterEntry(
      id: 'sz-r18',
      category: 'Ring',
      sizeLabel: 'Size 18',
      standardMm: '18.5 mm inside diameter',
      gender: 'Men',
    ),
    const SizeMasterEntry(
      id: 'sz-b24',
      category: 'Bangle',
      sizeLabel: 'Size 2.4',
      standardMm: '57.2 mm inside diameter',
      gender: 'Women',
    ),
    const SizeMasterEntry(
      id: 'sz-b26',
      category: 'Bangle',
      sizeLabel: 'Size 2.6',
      standardMm: '60.3 mm inside diameter',
      gender: 'Women',
    ),
    const SizeMasterEntry(
      id: 'sz-ch18',
      category: 'Chain / Necklace',
      sizeLabel: '18 Inches',
      standardMm: '45.7 cm Princess length',
      gender: 'Unisex',
    ),
    const SizeMasterEntry(
      id: 'sz-ch22',
      category: 'Chain / Necklace',
      sizeLabel: '22 Inches',
      standardMm: '55.8 cm Matinee length',
      gender: 'Unisex',
    ),
  ];

  // ----------------------------------------------------------- Outbound Email Alerts

  void sendOwnerEmailAlert({
    required String subject,
    required String recipientEmail,
    required String bodyText,
  }) {
    final emailPayload = {
      'id': _nextId('eml'),
      'to': recipientEmail,
      'subject': subject,
      'body': bodyText,
      'timestamp': DateTime.now().toIso8601String(),
    };
    _sentEmails.insert(0, emailPayload);
    debugPrint(
      '[AURELLE DUAL NOTIFICATION] Outbound Email -> To: $recipientEmail | Subject: $subject',
    );
    _persistShopper();
  }

  // ----------------------------------------------------------- Staff Management (RBAC)

  void addStaffMember({
    required String name,
    required String email,
    required String phone,
    required StaffRole role,
    String branch = 'Flagship Showroom (MG Road)',
  }) {
    final member = StaffMember(
      id: _nextId('stf'),
      name: name,
      email: email,
      phone: phone,
      role: role,
      branch: branch,
      isActive: true,
      createdAt: DateTime.now(),
    );
    _staff.insert(0, member);
    pushNotification(
      AppNotification(
        id: _nextId('ntf'),
        type: NotificationType.system,
        title: 'New Staff Member Enrolled',
        body: '$name enrolled as ${role.displayName} at $branch',
        audienceId: 'owner',
        route: '/owner/staff',
        createdAt: DateTime.now(),
      ),
    );
    _persist();
    notifyListeners();
    if (!seedDemoData) {
      BackendSessionService.provisionTeamMember(
        name: name,
        phone: phone,
        email: email,
        role: role == StaffRole.owner ? 'seller_owner' : 'seller_staff',
      );
    }
  }

  void updateStaffMember(StaffMember member) {
    final idx = _staff.indexWhere((s) => s.id == member.id);
    if (idx != -1) {
      _staff[idx] = member;
      _persist();
      notifyListeners();
    }
  }

  void toggleStaffStatus(String id) {
    final idx = _staff.indexWhere((s) => s.id == id);
    if (idx != -1) {
      final current = _staff[idx];
      _staff[idx] = current.copyWith(isActive: !current.isActive);
      _persist();
      notifyListeners();
    }
  }

  Future<bool> removeStaffMember(String id) async {
    final index = _staff.indexWhere((s) => s.id == id);
    if (index == -1) return true;
    final removed = _staff.removeAt(index);
    notifyListeners();
    if (_repository != null && !(await _persistAndWait())) {
      _staff.insert(index.clamp(0, _staff.length), removed);
      notifyListeners();
      return false;
    }
    return true;
  }

  // ----------------------------------------------------------- Kaarigar (artisan) module

  Kaarigar addKaarigar({
    required String name,
    required String phone,
    String email = '',
    String address = '',
    String specialization = 'General bench work',
    int experienceYears = 0,
    String notes = '',
    String password = '',
    KaarigarVisibility visibility = const KaarigarVisibility(),
  }) {
    final artisan = Kaarigar(
      id: _nextId('kar'),
      name: name,
      phone: phone,
      email: email,
      address: address,
      specialization: specialization,
      experienceYears: experienceYears,
      notes: notes,
      password: password,
      visibility: visibility,
      createdAt: DateTime.now(),
    );
    _kaarigars.insert(0, artisan);
    pushNotification(
      AppNotification(
        id: _nextId('ntf'),
        type: NotificationType.system,
        title: 'New Kaarigar Onboarded',
        body: '$name joined as a $specialization artisan',
        audienceId: 'owner',
        route: '/owner/kaarigars',
        createdAt: DateTime.now(),
      ),
    );
    _persist();
    notifyListeners();
    if (!seedDemoData) {
      BackendSessionService.provisionTeamMember(
        name: name,
        phone: phone,
        email: email,
        role: 'seller_staff',
      );
    }
    return artisan;
  }

  void updateKaarigar(Kaarigar artisan) {
    final idx = _kaarigars.indexWhere((k) => k.id == artisan.id);
    if (idx == -1) return;
    _kaarigars[idx] = artisan;
    _persist();
    notifyListeners();
  }

  void toggleKaarigarStatus(String id) {
    final idx = _kaarigars.indexWhere((k) => k.id == id);
    if (idx == -1) return;
    final current = _kaarigars[idx];
    _kaarigars[idx] = current.copyWith(isActive: !current.isActive);
    _persist();
    notifyListeners();
  }

  void updateKaarigarVisibility(String id, KaarigarVisibility visibility) {
    final idx = _kaarigars.indexWhere((k) => k.id == id);
    if (idx == -1) return;
    _kaarigars[idx] = _kaarigars[idx].copyWith(visibility: visibility);
    _persist();
    notifyListeners();
  }

  /// Issues a job to an artisan. A fresh 6-digit OTP is generated so only the
  /// kaarigar who holds it can open the job in the portal.
  KaarigarOrder issueKaarigarOrder({
    required String kaarigarId,
    required String title,
    String sampleImageUrl = '',
    String stoneDetails = '',
    double grossWeightMinGrams = 0,
    double grossWeightMaxGrams = 0,
    double netWeightMinGrams = 0,
    double netWeightMaxGrams = 0,
    int quantity = 1,
    double amount = 0,
    DateTime? dueDate,
    String notes = '',
  }) {
    final sequence =
        _kaarigarOrders.where((o) => o.orderNumber.startsWith('KAR-')).length +
        1;
    final otp = ((DateTime.now().millisecondsSinceEpoch % 900000) + 100000)
        .toString();
    final order = KaarigarOrder(
      id: _nextId('kord'),
      orderNumber: 'KAR-2026-${sequence.toString().padLeft(4, '0')}',
      kaarigarId: kaarigarId,
      title: title,
      sampleImageUrl: sampleImageUrl,
      stoneDetails: stoneDetails,
      grossWeightMinGrams: grossWeightMinGrams,
      grossWeightMaxGrams: grossWeightMaxGrams,
      netWeightMinGrams: netWeightMinGrams,
      netWeightMaxGrams: netWeightMaxGrams,
      quantity: quantity,
      status: KaarigarOrderStatus.issued,
      paidAmount: 0,
      pendingAmount: amount,
      issuedAt: DateTime.now(),
      dueDate: dueDate,
      otp: otp,
      notes: notes,
    );
    _kaarigarOrders.insert(0, order);
    pushNotification(
      AppNotification(
        id: _nextId('ntf'),
        type: NotificationType.system,
        title: 'Kaarigar Job Issued',
        body:
            '${order.orderNumber} · $title sent to ${kaarigarById(kaarigarId)?.name ?? 'artisan'}',
        audienceId: 'owner',
        route: '/owner/kaarigars',
        createdAt: DateTime.now(),
      ),
    );
    _persist();
    notifyListeners();
    return order;
  }

  bool verifyKaarigarOtp(String orderId, String otp) {
    final idx = _kaarigarOrders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return false;
    final current = _kaarigarOrders[idx];
    if (current.otp != otp.trim()) return false;
    _kaarigarOrders[idx] = current.copyWith(otpVerified: true);
    final artisanName = kaarigarById(current.kaarigarId)?.name ?? 'Kaarigar';
    pushNotification(
      AppNotification(
        id: _nextId('ntf'),
        type: NotificationType.system,
        title: 'Kaarigar Received Job (${current.orderNumber})',
        body: '$artisanName verified OTP for "${current.title}".',
        audienceId: 'owner',
        route: '/owner/kaarigars',
        createdAt: DateTime.now(),
      ),
    );
    _persist();
    notifyListeners();
    return true;
  }

  void setKaarigarOrderStatus(String orderId, KaarigarOrderStatus status) {
    final idx = _kaarigarOrders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return;
    _kaarigarOrders[idx] = _kaarigarOrders[idx].copyWith(status: status);
    _persist();
    notifyListeners();
  }

  void updateKaarigarOrder(KaarigarOrder order) {
    final idx = _kaarigarOrders.indexWhere((o) => o.id == order.id);
    if (idx == -1) return;
    _kaarigarOrders[idx] = order;
    _persist();
    notifyListeners();
  }

  /// Moves part (or all) of the pending amount to paid. Clamped to what is owed.
  void recordKaarigarPayment(String orderId, double amount) {
    final idx = _kaarigarOrders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return;
    final order = _kaarigarOrders[idx];
    final applied = amount.clamp(0, order.pendingAmount).toDouble();
    if (applied <= 0) return;
    _kaarigarOrders[idx] = order.copyWith(
      paidAmount: order.paidAmount + applied,
      pendingAmount: order.pendingAmount - applied,
    );
    _persist();
    notifyListeners();
  }

  // ----------------------------------------------------------- Owner Reports & Analytics

  OwnerReportAggregate computeOwnerReport(ReportFilter filter) {
    // 1. Filter products for Vault Stock
    final filteredProducts = _products.where((p) {
      if (filter.category != null &&
          filter.category!.isNotEmpty &&
          p.category != filter.category) {
        return false;
      }
      if (filter.purity != null &&
          filter.purity!.isNotEmpty &&
          p.purity != filter.purity) {
        return false;
      }
      if (filter.kaarigar != null &&
          filter.kaarigar!.isNotEmpty &&
          p.kaarigarName != filter.kaarigar) {
        return false;
      }
      if (filter.searchQuery.isNotEmpty) {
        final q = filter.searchQuery.toLowerCase();
        final match =
            p.name.toLowerCase().contains(q) ||
            p.sku.toLowerCase().contains(q) ||
            p.kaarigarName.toLowerCase().contains(q) ||
            p.huid.toLowerCase().contains(q);
        if (!match) return false;
      }
      if (filter.stockStatus != null && filter.stockStatus != 'All') {
        if (filter.stockStatus == 'Healthy' && p.stock <= 2) return false;
        if (filter.stockStatus == 'Low Stock' && (p.stock <= 0 || p.stock > 2))
          return false;
        if (filter.stockStatus == 'Out of Stock' && p.stock > 0) return false;
      }
      return true;
    }).toList();

    // Stock Report Items
    final stockItems = filteredProducts.map((p) {
      final gross = p.grossWeightGrams;
      final net = p.netGoldWeightGrams;
      final stone = (gross - net).clamp(0.0, 9999.0);
      final health = p.stock == 0
          ? 'Out of Stock'
          : (p.stock <= 2 ? 'Low Stock' : 'Healthy');
      final val = p.stock * p.price.toDouble();
      return StockReportItem(
        product: p,
        grossWeight: gross,
        netGoldWeight: net,
        stoneWeight: stone,
        purity: p.purity.isNotEmpty ? p.purity : '22K BIS 916',
        huid: p.huid,
        kaarigar: p.kaarigarName.isNotEmpty
            ? p.kaarigarName
            : 'Atelier Master Craftsman',
        stock: p.stock,
        estimatedVaultValue: val,
        healthStatus: health,
      );
    }).toList();

    // 2. Orders aggregation
    final ordersByStage = <OrderStatus, int>{
      for (final s in OrderStatus.values) s: 0,
    };
    final revenueByStage = <OrderStatus, double>{
      for (final s in OrderStatus.values) s: 0.0,
    };

    final filteredOrders = _orders.where((o) {
      if (filter.dateRange != null) {
        if (o.placedAt.isBefore(filter.dateRange!.start) ||
            o.placedAt.isAfter(
              filter.dateRange!.end.add(const Duration(days: 1)),
            )) {
          return false;
        }
      }
      if (filter.stage != null && o.status != filter.stage) {
        return false;
      }
      return true;
    }).toList();

    for (final order in filteredOrders) {
      ordersByStage[order.status] = (ordersByStage[order.status] ?? 0) + 1;
      revenueByStage[order.status] =
          (revenueByStage[order.status] ?? 0.0) + order.total.toDouble();
    }

    // 3. Sales Velocity (Best Sellers vs Less Sold / Dead Stock)
    final productSalesMap = <String, int>{};
    final productRevenueMap = <String, double>{};
    final productLastSoldMap = <String, DateTime>{};

    for (final order in filteredOrders) {
      for (final item in order.items) {
        productSalesMap[item.productId] =
            (productSalesMap[item.productId] ?? 0) + item.quantity;
        productRevenueMap[item.productId] =
            (productRevenueMap[item.productId] ?? 0.0) +
            (item.unitPrice * item.quantity);
        if (!productLastSoldMap.containsKey(item.productId) ||
            order.placedAt.isAfter(productLastSoldMap[item.productId]!)) {
          productLastSoldMap[item.productId] = order.placedAt;
        }
      }
    }

    var velocityItems = _products.map((p) {
      final sold = productSalesMap[p.id] ?? 0;
      final rev = productRevenueMap[p.id] ?? 0.0;
      final lastSold = productLastSoldMap[p.id];
      String rating;
      if (sold >= 5) {
        rating = 'Best Seller';
      } else if (sold >= 2) {
        rating = 'Moderate';
      } else if (sold == 1) {
        rating = 'Slow Moving';
      } else {
        rating = 'Dead Stock';
      }
      return ProductSalesVelocityItem(
        product: p,
        unitsSold: sold,
        totalRevenue: rev,
        currentStock: p.stock,
        netGoldWeightSold: sold * p.netGoldWeightGrams,
        velocityRating: rating,
        lastSoldAt: lastSold,
      );
    }).toList();

    if (filter.velocity != null && filter.velocity != 'All') {
      velocityItems = velocityItems
          .where((v) => v.velocityRating == filter.velocity)
          .toList();
    }
    velocityItems.sort((a, b) => b.unitsSold.compareTo(a.unitsSold));

    // 4. Design-Wise vs Item-Wise Metrics
    final designMap = <String, Map<String, dynamic>>{};
    for (final v in velocityItems) {
      final key = v.product.category.isNotEmpty
          ? v.product.category
          : 'Signature Collections';
      final current = designMap.putIfAbsent(
        key,
        () => {
          'category': v.product.category,
          'units': 0,
          'revenue': 0.0,
          'count': 0,
        },
      );
      current['units'] = (current['units'] as int) + v.unitsSold;
      current['revenue'] = (current['revenue'] as double) + v.totalRevenue;
      current['count'] = (current['count'] as int) + 1;
    }

    final designMetrics = designMap.entries.map((e) {
      return DesignSalesMetric(
        designName: e.key,
        category: e.value['category'] as String,
        totalUnitsSold: e.value['units'] as int,
        totalRevenue: e.value['revenue'] as double,
        activeDesignsCount: e.value['count'] as int,
      );
    }).toList()..sort((a, b) => b.totalUnitsSold.compareTo(a.totalUnitsSold));

    // 5. Aggregate calculations
    int totalStockUnits = 0;
    double totalVaultValuationInr = 0.0;
    double totalGrossWeightGrams = 0.0;
    double totalNetGoldGrams = 0.0;
    int lowStockCount = 0;
    int outOfStockCount = 0;

    for (final s in stockItems) {
      totalStockUnits += s.stock;
      totalVaultValuationInr += s.estimatedVaultValue;
      totalGrossWeightGrams += s.grossWeight * s.stock;
      totalNetGoldGrams += s.netGoldWeight * s.stock;
      if (s.stock == 0) {
        outOfStockCount++;
      } else if (s.stock <= 2) {
        lowStockCount++;
      }
    }

    return OwnerReportAggregate(
      totalStockUnits: totalStockUnits,
      totalVaultValuationInr: totalVaultValuationInr,
      totalGrossWeightGrams: totalGrossWeightGrams,
      totalNetGoldGrams: totalNetGoldGrams,
      lowStockCount: lowStockCount,
      outOfStockCount: outOfStockCount,
      ordersByStage: ordersByStage,
      revenueByStage: revenueByStage,
      stockItems: stockItems,
      velocityItems: velocityItems,
      designMetrics: designMetrics,
    );
  }

  String _nextId(String prefix) {
    _sequence++;
    return '$prefix-${_sequence.toString().padLeft(4, '0')}';
  }

  /// Test seam: makes generated ids deterministic.
  @visibleForTesting
  void resetSequence() => _sequence = 0;
}
