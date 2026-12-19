import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'constants/api_constants.dart';
import 'core/backend_catalog_repository.dart';
import 'core/models/notification.dart';
import 'core/models/user.dart';
import 'core/router/app_router.dart';
import 'core/services/customer_address_service.dart';
import 'core/services/app_issue_reporter.dart';
import 'core/services/screenshot_protection_service.dart';
import 'core/store/commerce_store.dart';
import 'core/store/erp_store.dart';
import 'core/user_prefs_store.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/config/providers/business_config_provider.dart';
import 'features/settings/providers/appearance_provider.dart';
import 'features/search/search_overlay.dart';
import 'services/backend_session_service.dart';
import 'services/realtime_socket_service.dart';
import 'utils/token_manager.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Cap image cache to reduce memory on web/low-end devices.
  PaintingBinding.instance.imageCache.maximumSize = 100;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 50 << 20;
  // Silence debug prints in release builds.
  if (!kDebugMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }
  _installErrorReporting();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  final screenshotService = ScreenshotProtectionService();
  await screenshotService.initialize();
  await ApiConstants.initialize();
  await TokenManager.initialize();

  runApp(const EcommerceApp());
}

void _installErrorReporting() {
  final previousFlutterHandler = FlutterError.onError;
  FlutterError.onError = (details) {
    if (previousFlutterHandler != null) {
      previousFlutterHandler(details);
    } else {
      FlutterError.presentError(details);
    }
    unawaited(
      AppIssueReporter.report(
        category: 'app_error',
        screen: 'Application',
        operation: 'Unhandled UI exception',
      ),
    );
  };

  final previousPlatformHandler = PlatformDispatcher.instance.onError;
  PlatformDispatcher.instance.onError = (error, stack) {
    unawaited(
      AppIssueReporter.report(
        category: 'app_error',
        screen: 'Application',
        operation: 'Unhandled runtime exception',
      ),
    );
    return previousPlatformHandler?.call(error, stack) ?? false;
  };
}

class EcommerceApp extends StatefulWidget {
  const EcommerceApp({super.key});

  @override
  State<EcommerceApp> createState() => _EcommerceAppState();
}

class _EcommerceAppState extends State<EcommerceApp> {
  late final BusinessConfigProvider _configProvider;
  late final AuthProvider _authProvider;
  late final AppearanceProvider _appearanceProvider;
  late final CommerceStore _store;
  late final ErpStore _erpStore;
  late final GoRouter _router;
  final RealtimeSocketService _realtime = RealtimeSocketService();

  String _seededCategories = '';
  String _syncedUserKey = '';
  bool _realtimeWasConnected = false;
  bool _realtimeConnectedOnce = false;
  Timer? _overdueTimer;

  @override
  void initState() {
    super.initState();
    _configProvider = BusinessConfigProvider()..load();
    _authProvider = AuthProvider(requireBackendUserCheck: true)..restore();
    _appearanceProvider = AppearanceProvider()..load();
    _store = CommerceStore(
      // Everything lives in Postgres; local storage keeps only the auth
      // session (auto login).
      repository: BackendCatalogRepository(),
      seedDemoData: false,
    )..loadCms();
    _realtime.addListener(_handleRealtimeConnectionStatus);
    _erpStore = ErpStore();
    _erpStore.addListener(_checkOverdueOrders);
    // Defer non-critical ErpStore load to after first frame to reduce
    // initial bind time.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_erpStore.loadPublicCompanySettings());
    });
    _overdueTimer = Timer.periodic(
      const Duration(minutes: 15),
      (_) {
        _checkOverdueOrders();
        final user = _authProvider.user;
        if (_authProvider.isSignedIn && user?.role == UserRole.owner) {
          unawaited(_erpStore.checkDeliveryDueAlerts(broadcast: true));
        }
      },
    );
    _router = buildAppRouter(auth: _authProvider, erpStore: _erpStore);

    // The catalogue is derived from the chosen business type, so it is
    // rebuilt whenever that type changes.
    _configProvider.addListener(_syncCatalog);
    _authProvider.addListener(_syncAuthOrders);
    _syncCatalog();
    _syncAuthOrders();
  }

  void _checkOverdueOrders() {
    if (_erpStore.isLoading) return;
    final user = _authProvider.user;
    if (!_authProvider.isSignedIn || user?.role != UserRole.owner) return;

    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final todayKey =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

    for (final order in _erpStore.workshopOrders) {
      if (order.status == 'consumed' ||
          order.status == 'settled' ||
          order.status == 'cancelled') {
        continue;
      }
      final expected = order.effectiveDueDate?.toLocal();
      if (expected == null) continue;
      final expectedDate = DateTime(
        expected.year,
        expected.month,
        expected.day,
      );
      final daysUntil = expectedDate.difference(todayDate).inDays;
      if (daysUntil > 2) continue;
      final dateKey =
          '${expected.year}-${expected.month.toString().padLeft(2, '0')}-${expected.day.toString().padLeft(2, '0')}';
      final isOverdue = daysUntil < 0;
      final timingText = isOverdue
          ? '${-daysUntil} day(s) past ${order.revisedDate == null ? 'expected' : 'revised'} date'
          : (daysUntil == 0
                ? 'due today'
                : 'due in $daysUntil day(s)');
      _store.pushNotificationOnce(
        AppNotification(
          id: 'due-workshop-${order.id}-$dateKey-$todayKey',
          type: NotificationType.orderStatus,
          title: isOverdue
              ? 'Workshop order overdue · ${order.orderNumber}'
              : 'Kaarigar delivery due soon · ${order.orderNumber}',
          body:
              '${order.kaarigarName} · ${order.customerName.isEmpty ? 'Stock lot' : order.customerName} · $timingText.',
          audienceId: 'owner',
          route: '/owner/workshop',
          createdAt: DateTime.now(),
        ),
        persist: false,
      );
    }

    for (final order in _erpStore.customerOrders) {
      if (order.deliveryStatus == 'delivered' ||
          order.status == 'cancelled' ||
          order.status == 'rejected' ||
          order.status == 'returned') {
        continue;
      }
      final expected = order.effectiveDeliveryDate?.toLocal();
      if (expected == null) continue;
      final expectedDate = DateTime(
        expected.year,
        expected.month,
        expected.day,
      );
      final daysUntil = expectedDate.difference(todayDate).inDays;
      if (daysUntil > 2) continue;
      final dateKey =
          '${expected.year}-${expected.month.toString().padLeft(2, '0')}-${expected.day.toString().padLeft(2, '0')}';
      final isOverdue = daysUntil < 0;
      final timingText = isOverdue
          ? '${-daysUntil} day(s) past ${order.revisedDeliveryDate == null ? 'expected' : 'revised'} date'
          : (daysUntil == 0
                ? 'delivery due today'
                : 'delivery due in $daysUntil day(s)');
      _store.pushNotificationOnce(
        AppNotification(
          id: 'due-b2b-${order.id}-$dateKey-$todayKey',
          type: NotificationType.orderStatus,
          title: isOverdue
              ? 'Customer delivery overdue · ${order.orderNumber}'
              : 'Customer delivery due soon · ${order.orderNumber}',
          body:
              '${order.customerName} · ${order.deliveredQuantity}/${order.totalQuantity} item(s) delivered · $timingText.',
          audienceId: 'owner',
          route: '/owner/orders',
          createdAt: DateTime.now(),
        ),
        persist: false,
      );
    }

    for (final order in _erpStore.customOrders) {
      if (order.isConverted || order.status.name == 'rejected') {
        continue;
      }
      final expected = order.effectiveDeliveryDate?.toLocal();
      if (expected == null) continue;
      final expectedDate = DateTime(
        expected.year,
        expected.month,
        expected.day,
      );
      final daysUntil = expectedDate.difference(todayDate).inDays;
      if (daysUntil > 2) continue;
      final dateKey =
          '${expected.year}-${expected.month.toString().padLeft(2, '0')}-${expected.day.toString().padLeft(2, '0')}';
      final isOverdue = daysUntil < 0;
      final timingText = isOverdue
          ? '${-daysUntil} day(s) overdue'
          : (daysUntil == 0 ? 'due today' : 'due in $daysUntil day(s)');
      _store.pushNotificationOnce(
        AppNotification(
          id: 'due-custom-${order.id}-$dateKey-$todayKey',
          type: NotificationType.orderStatus,
          title: isOverdue
              ? 'Custom order overdue · ${order.customOrderNumber}'
              : 'Custom order due soon · ${order.customOrderNumber}',
          body: '${order.customerName} · $timingText.',
          audienceId: 'owner',
          route: '/owner/order-review',
          createdAt: DateTime.now(),
        ),
        persist: false,
      );
    }
  }

  void _handleRealtimeConnectionStatus() {
    if (_realtime.isConnected) {
      if (_realtimeWasConnected) return;
      _realtimeWasConnected = true;
      final isReconnect = _realtimeConnectedOnce;
      _realtimeConnectedOnce = true;
      unawaited(_store.loadCms());
      if (isReconnect) {
        unawaited(_store.fetchLiveCatalog(force: true));
      }
      return;
    }
    _realtimeWasConnected = false;
  }

  void _syncAuthOrders() {
    final user = _authProvider.user;
    if (!_authProvider.isSignedIn || user == null) {
      final wasSynced = _syncedUserKey.isNotEmpty;
      _syncedUserKey = '';
      _realtime.disconnect();
      if (wasSynced) {
        _erpStore.clearSessionData();
      }
      return;
    }
    final key = '${user.id}:${user.role.name}';
    if (key == _syncedUserKey) return;
    _syncedUserKey = key;

    Future<void>(() async {
      await BackendSessionService.ensureSession(
        role: user.role,
        name: user.displayName,
        email: user.email,
        phone: user.phone,
        createIfMissing: !_authProvider.requireBackendUserCheck,
      );
      final token = TokenManager.getToken();
      final hasSession = token != null && token.isNotEmpty;
      if (hasSession && user.role == UserRole.owner) {
        await _store.loadOwnerNotifications();
      }
      if (hasSession) {
        _realtime.connect(
          token: token,
          isOwner: user.role == UserRole.owner,
          onEvent: (event) {
            final isOwner = user.role == UserRole.owner;
            final isKaarigar = user.role == UserRole.kaarigar;
            _store.handleRealtimeEvent(
              event,
              isOwner: isOwner,
              isKaarigar: isKaarigar,
              currentUserId: user.id,
            );
            _erpStore.handleRealtimeEvent(
              event,
              isOwner: isOwner,
              isKaarigar: isKaarigar,
            );
            final type = event['type'];
            final payload = event['payload'];
            if (type == 'user.prefs.updated' &&
                payload is Map &&
                payload['prefs'] is Map) {
              final prefs = Map<String, Object?>.from(payload['prefs'] as Map);
              UserPrefsStore.instance.applyRealtimePrefs(prefs);
              _appearanceProvider.applyRealtimePreferences();
              _configProvider.applyRealtimePreferences();
              _store.applyRealtimeUserPrefs(prefs);
            } else if (type == 'user.profile.updated' &&
                payload is Map &&
                payload['profile'] is Map) {
              _authProvider.applyRealtimeProfile(
                Map<String, dynamic>.from(payload['profile'] as Map),
              );
            } else if ((type == 'address.created' ||
                    type == 'address.updated' ||
                    type == 'address.deleted') &&
                payload is Map) {
              CustomerAddressService.publishRealtimeEvent(event);
            }
          },
        );
      }
      await Future.wait([
        _store.loadCms(),
        if (hasSession && user.role != UserRole.kaarigar)
          _store.fetchLiveOrders(
            isOwner: user.role == UserRole.owner,
            currentCustomerId: user.id,
            force: true,
          ),
        () async {
          final prefs = await UserPrefsStore.instance.reload();
          _appearanceProvider.applyRealtimePreferences();
          _configProvider.applyRealtimePreferences();
          _store.applyRealtimeUserPrefs(prefs);
        }(),
        if (hasSession && user.role == UserRole.owner)
          _erpStore.loadAllOwnerData(currentUserPhone: user.phone),
        if (hasSession && user.role == UserRole.customer) ...[
          _erpStore.fetchMyCustomerOrders(),
          _erpStore.fetchMyPayments(),
        ],
        if (hasSession && user.role == UserRole.kaarigar) ...[
          _erpStore.fetchMyKaarigarProfile(),
          _erpStore.fetchMyWorkshopOrders(),
        ],
      ]);
      _checkOverdueOrders();
    });
  }

  void _syncCatalog() {
    if (!_configProvider.isLoaded) return;
    final categories = _configProvider.config.categories;
    final key = categories.join('|');
    if (key == _seededCategories) return;
    final hadSeeded = _seededCategories.isNotEmpty;
    _seededCategories = key;
    _store.fetchLiveCatalog(force: hadSeeded);
  }

  @override
  void dispose() {
    _configProvider.removeListener(_syncCatalog);
    _authProvider.removeListener(_syncAuthOrders);
    _realtime.removeListener(_handleRealtimeConnectionStatus);
    _erpStore.removeListener(_checkOverdueOrders);
    _overdueTimer?.cancel();
    _router.dispose();
    _realtime.dispose();
    _store.dispose();
    _erpStore.dispose();
    _authProvider.dispose();
    _configProvider.dispose();
    _appearanceProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<BusinessConfigProvider>.value(
          value: _configProvider,
        ),
        ChangeNotifierProvider<AuthProvider>.value(value: _authProvider),
        ChangeNotifierProvider<AppearanceProvider>.value(
          value: _appearanceProvider,
        ),
        ChangeNotifierProvider<CommerceStore>.value(value: _store),
        ChangeNotifierProvider<ErpStore>.value(value: _erpStore),
        ChangeNotifierProvider<RealtimeSocketService>.value(value: _realtime),
      ],
      child: Consumer2<BusinessConfigProvider, AppearanceProvider>(
        builder: (context, configProvider, appearance, _) {
          final config = configProvider.config;
          final headingFont = appearance.headingFont;
          return MaterialApp.router(
            title: config.name,
            debugShowCheckedModeBanner: false,
            theme: config.getTheme(headingFont: headingFont),
            darkTheme: config.getDarkTheme(headingFont: headingFont),
            themeMode: appearance.themeMode,
            routerConfig: _router,
            // §10.73: typography stays scalable but bounded — the system
            // setting multiplied by the user's chosen size stays within
            // 1.0–1.4× so the dense B2B layouts never clip.
            builder: (context, child) {
              final media = MediaQuery.of(context);
              final scale = appearance.effectiveTextScale(
                media.textScaler.scale(1.0),
              );
              return SearchShortcutHost(
                child: MediaQuery(
                  data: media.copyWith(textScaler: TextScaler.linear(scale)),
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
