import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../constants/api_constants.dart';
import '../../services/backend_session_service.dart';
import '../net/authed_client.dart';
import '../../utils/token_manager.dart';
import '../models/erp_models.dart';

/// Dedicated ERP operational store backed strictly by PostgreSQL (Zero Mock Fallbacks).
///
/// Manages Company Branding & Terms, Staff CRUD RBAC, Numeric/Alphanumeric SKU & Batch Generators,
/// Daily Metal+Purity Bullion Rates, Workshop Orders/Consumption/Kaarigars/Wages,
/// Customer Reservation/Custom Orders & Due Payment History, Billing POS, Sales Returns,
/// Universal Invoices, 9 Data-Table Reports, and Excel Bulk Import.
class ErpStore extends ChangeNotifier {
  ErpStore({http.Client? client}) : _client = client ?? AuthedClient();

  /// Adds the JWT and transparently retries once after renewing an expired
  /// access token, so the owner console never gets stranded on 401s.
  final http.Client _client;

  CompanySettingsModel companySettings = const CompanySettingsModel();
  SkuBatchConfigModel skuBatchConfig = const SkuBatchConfigModel();
  final List<StockBatchSessionModel> batches = [];
  StockBatchSessionModel? activeBatch;

  final List<InvoiceTemplateConfigModel> invoiceTemplates = [];
  final List<StaffPermissionProfileModel> staffProfiles = [];
  StaffPermissionProfileModel? currentStaffProfile;

  final List<GoldRateMatrixEntry> goldRates = [];
  final List<ErpKaarigarModel> kaarigars = [];
  final List<WorkshopOrderModel> workshopOrders = [];
  final List<WorkshopConsumptionModel> consumptionLogs = [];
  final List<UnstockedWorkshopOrderModel> unstockedOrders = [];
  final List<KaarigarPaymentModel> kaarigarPayments = [];

  final List<ErpCustomerModel> erpCustomers = [];
  final List<ErpCustomerOrderModel> customerOrders = [];
  final List<CustomerPaymentLogModel> myPayments = [];
  final List<ErpCustomerOrderModel> eligibleBillingOrders = [];
  final List<CustomInvoiceModel> billingHistory = [];
  final List<SalesReturnModel> salesReturns = [];
  final List<CustomInvoiceModel> customInvoices = [];
  final List<ErpStockRowModel> stockRows = [];
  int stockRowsRevision = 0;
  
  // Transport Stocks

  // â”€â”€â”€ Delivery Options & Due Alerts â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  final List<DeliveryOptionModel> deliveryOptions = [];
  final List<DeliveryDueAlertModel> deliveryDueAlerts = [];

  /// Unconverted customer custom orders that are still eligible to become a
  /// workshop/shop order (already-converted orders never reappear).
  List<CustomOrderModel> get convertibleCustomOrders {
    final linkedCustomIds = workshopOrders
        .where((wo) => wo.status != 'cancelled' && (wo.customOrderId ?? '').isNotEmpty)
        .map((wo) => wo.customOrderId!)
        .toSet();
    return customOrders
        .where(
          (o) =>
              !o.isConverted &&
              o.status != CustomOrderStatus.rejected &&
              !linkedCustomIds.contains(o.id),
        )
        .toList();
  }

  /// Customer orders not yet linked to a non-cancelled workshop order.
  List<ErpCustomerOrderModel> get convertibleCustomerOrders {
    final linkedCustomerOrderIds = workshopOrders
        .where((wo) => wo.status != 'cancelled' && (wo.customerOrderId ?? '').isNotEmpty)
        .map((wo) => wo.customerOrderId!)
        .toSet();
    return customerOrders
        .where(
          (o) =>
              o.status != 'cancelled' &&
              o.status != 'rejected' &&
              o.status != 'returned' &&
              !linkedCustomerOrderIds.contains(o.id),
        )
        .toList();
  }

  bool isLoading = false;
  String? lastError;
  String? kaarigarProfileError;
  String? kaarigarOrdersError;

  int _batchDepth = 0;
  bool _pendingNotify = false;
  final Map<String, Future<void>> _inFlightLoads = {};

  void clearSessionData() {
    batches.clear();
    activeBatch = null;
    invoiceTemplates.clear();
    staffProfiles.clear();
    currentStaffProfile = null;
    goldRates.clear();
    kaarigars.clear();
    workshopOrders.clear();
    consumptionLogs.clear();
    unstockedOrders.clear();
    kaarigarPayments.clear();
    erpCustomers.clear();
    customerOrders.clear();
    customOrders.clear();
    myPayments.clear();
    eligibleBillingOrders.clear();
    billingHistory.clear();
    salesReturns.clear();
    customInvoices.clear();
    stockRows.clear();
    deliveryDueAlerts.clear();
    kaarigarProfileError = null;
    kaarigarOrdersError = null;
    lastError = null;
    stockRowsRevision += 1;
    notifyListeners();
  }

  Future<void> _coalesceLoad(String key, Future<void> Function() task) {
    final existing = _inFlightLoads[key];
    if (existing != null) return existing;
    late final Future<void> future;
    future = task().whenComplete(() {
      if (identical(_inFlightLoads[key], future)) {
        _inFlightLoads.remove(key);
      }
    });
    _inFlightLoads[key] = future;
    return future;
  }

  void _beginBatch() {
    _batchDepth++;
  }

  void _endBatch() {
    if (_batchDepth > 0) _batchDepth--;
    if (_batchDepth == 0 && _pendingNotify) {
      _pendingNotify = false;
      super.notifyListeners();
    }
  }

  @override
  void notifyListeners() {
    if (_batchDepth > 0) {
      _pendingNotify = true;
      return;
    }
    super.notifyListeners();
  }

  Map<String, String> _headers({bool jsonBody = true}) {
    final token = TokenManager.getToken();
    return {
      if (jsonBody) 'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static bool _isDeleteSuccess(int statusCode) =>
      (statusCode >= 200 && statusCode < 300) || statusCode == 404;

  static String _parseDeleteError(
    int statusCode,
    String body,
    String fallback,
  ) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final msg =
            decoded['detail']?.toString().trim() ??
            decoded['message']?.toString().trim() ??
            decoded['title']?.toString().trim();
        if (msg != null && msg.isNotEmpty) return msg;
      }
    } catch (_) {}
    if (statusCode == 403) return 'You do not have permission to delete this item.';
    if (statusCode == 401) return 'Session expired. Please sign in again.';
    return fallback;
  }

  /// Checks whether the signed-in owner/staff has [action] on [screen].
  bool get isSuperAdmin =>
      (TokenManager.getRole() ?? '').toLowerCase() == 'admin';

  /// A loaded staff profile takes precedence; otherwise, access is deferred to
  /// the backend guard (owners retain their full-access fallback).
  bool canAccess({
    required bool isOwner,
    required String screen,
    String action = 'view',
  }) {
    final backendRole = (TokenManager.getRole() ?? '').toLowerCase();
    // Super Admin always holds unrestricted permission.
    if (backendRole == 'admin') {
      return true;
    }

    final profile = currentStaffProfile;
    if (profile != null) {
      if (!profile.isActive) return false;
      return profile.can(screen, action);
    }
    if (isOwner && backendRole == 'seller_owner') {
      return true;
    }
    if (isOwner && backendRole == 'seller_staff') return false;
    if (isOwner) return true;
    return true; // If no profile is loaded, defer to the backend guard.
  }

  Future<void> loadPublicCompanySettings() async {
    try {
      final resp = await http
          .get(Uri.parse('${ApiConstants.baseUrl}/api/v1/company/settings'))
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        companySettings = CompanySettingsModel.fromJson(
          Map<String, dynamic>.from(jsonDecode(resp.body) as Map),
        );
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Public company settings notice: $e');
    }
  }

  Future<void> loadAllOwnerData({String? currentUserPhone}) => _coalesceLoad(
    'owner_all',
    () async {
      // Renew rather than skip. A lapsed access token used to bail out here
      // before a single request went out, which left every owner list (staff,
      // kaarigars, customers, rates, orders, stock) empty while the console
      // still rendered â€” indistinguishable from "the data is gone".
      // The stored-credential check comes first so a signed-out start (and
      // widget tests) return without firing a login attempt.
      final stored = TokenManager.getToken() ?? TokenManager.getRefreshToken();
      if (stored == null || stored.isEmpty) return;
      final token = await BackendSessionService.ensureFreshToken();
      if (token == null || token.isEmpty) return;
      isLoading = true;
      notifyListeners();
      _beginBatch();
      try {
        await Future.wait([
          fetchCompanySettings(),
          fetchSkuBatchConfig(),
          fetchBatches(),
          fetchInvoiceTemplates(),
          fetchStaffPermissions(currentUserPhone: currentUserPhone),
          fetchGoldRates(),
          fetchKaarigars(),
          fetchWorkshopOrders(),
          fetchUnstockedOrders(),
          fetchErpCustomers(),
          fetchCustomerOrders(),
          fetchCustomOrders(),
          fetchEligibleBillingOrders(),
          fetchBillingHistory(),
          fetchSalesReturns(),
          fetchCustomInvoices(),
          fetchStockRows(),
          checkDeliveryDueAlerts(broadcast: true),
        ]);
      } finally {
        isLoading = false;
        _pendingNotify = true;
        _endBatch();
      }
    },
  );

  // â”€â”€â”€ Company Management â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<void> fetchCompanySettings() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/company/settings'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      companySettings = CompanySettingsModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(r.body) as Map),
      );
      notifyListeners();
    }
  }

  Future<bool> saveCompanySettings(CompanySettingsModel settings) async {
    final r = await _client.put(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/company/settings'),
      headers: _headers(),
      body: jsonEncode(settings.toJson()),
    );
    if (r.statusCode == 200) {
      companySettings = settings;
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<bool> saveCardDisplayConfig(StorefrontCardDisplayConfig cfg) async {
    try {
      final r = await _client.patch(
        Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/company/card-display'),
        headers: _headers(),
        body: jsonEncode(cfg.toJson()),
      );
      if (r.statusCode == 200) {
        companySettings = companySettings.copyWith(cardDisplayConfig: cfg);
        notifyListeners();
        return true;
      }
    } catch (e) {
      debugPrint('Card display config save notice: $e');
    }
    return false;
  }

  Future<Map<String, dynamic>?> fetchOwnerProductDetail(
    String productId,
  ) async {
    try {
      await BackendSessionService.ensureFreshToken();
      final r = await _client.get(
        Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/products/$productId'),
        headers: _headers(jsonBody: false),
      );
      if (r.statusCode == 200) {
        return Map<String, dynamic>.from(jsonDecode(r.body) as Map);
      }
    } catch (e) {
      debugPrint('Fetch owner product detail notice: $e');
    }
    return null;
  }

  Future<bool> deleteProduct(String productId) async {
    try {
      await BackendSessionService.ensureFreshToken();
      final r = await _client.delete(
        Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/products/$productId'),
        headers: _headers(jsonBody: false),
      );
      if (_isDeleteSuccess(r.statusCode)) {
        stockRows.removeWhere((row) => row.id == productId);
        lastError = null;
        notifyListeners();
        return true;
      }
      if (r.statusCode == 403) {
        lastError = 'Only Super Admin can delete stock items.';
      } else {
        lastError = _parseDeleteError(
          r.statusCode,
          r.body,
          'Could not delete the stock piece right now. Please try again.',
        );
      }
      notifyListeners();
    } catch (_) {
      lastError = 'Unable to reach the server to delete this stock piece.';
      notifyListeners();
    }
    return false;
  }

  Future<bool> bulkSetProductPublication({
    required List<String> productIds,
    required bool isPublished,
    StorefrontCardDisplayConfig? cardDisplayConfig,
  }) async {
    if (productIds.isEmpty) return false;
    try {
      if (isPublished && cardDisplayConfig != null) {
        await saveCardDisplayConfig(cardDisplayConfig);
      }
      final r = await _client.post(
        Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/products/bulk-publish'),
        headers: _headers(),
        body: jsonEncode({
          'productIds': productIds,
          'isPublished': isPublished,
        }),
      );
      if (r.statusCode == 200) {
        lastError = null;
        await fetchStockRows();
        return true;
      }
      lastError =
          'Could not update storefront visibility right now. Please try again.';
      notifyListeners();
    } catch (_) {
      lastError =
          'Could not reach the server to update visibility. Please try again.';
      notifyListeners();
    }
    return false;
  }

  // â”€â”€â”€ SKU & Batch Generator Settings & Sessions â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<void> fetchSkuBatchConfig() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/settings/sku-batch'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      skuBatchConfig = SkuBatchConfigModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(r.body) as Map),
      );
      notifyListeners();
    }
  }

  Future<bool> saveSkuBatchConfig(SkuBatchConfigModel cfg) async {
    final r = await _client.put(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/settings/sku-batch'),
      headers: _headers(),
      body: jsonEncode(cfg.toJson()),
    );
    if (r.statusCode == 200) {
      skuBatchConfig = SkuBatchConfigModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(r.body) as Map),
      );
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<String?> generateNextSku({
    String metalCode = '',
    String itemCode = '',
    String designCode = '',
    String brandCode = '',
    String purityCode = '',
    String floorCode = '',
  }) async {
    final r = await _client.post(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/sku/next'),
      headers: _headers(),
      body: jsonEncode({
        'metalCode': metalCode,
        'itemCode': itemCode,
        'designCode': designCode,
        'brandCode': brandCode,
        'purityCode': purityCode,
        'floorCode': floorCode,
      }),
    );
    if (r.statusCode == 200) {
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      return (j['sku'] ?? '').toString();
    }
    return null;
  }

  Future<void> fetchBatches() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/batches'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      batches
        ..clear()
        ..addAll(
          list.map(
            (e) => StockBatchSessionModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
      if (activeBatch != null) {
        final match = batches.where((b) => b.id == activeBatch!.id).toList();
        activeBatch = match.isEmpty ? null : match.first;
      }
      activeBatch ??= batches.where((b) => b.status == 'open').firstOrNull;
      notifyListeners();
    }
  }

  Future<StockBatchSessionModel?> startBatch({
    String batchLabel = '',
    String sourceMode = 'normal',
    String floorName = '',
  }) async {
    final r = await _client.post(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/batches'),
      headers: _headers(),
      body: jsonEncode({
        'batchLabel': batchLabel,
        'sourceMode': sourceMode,
        'floorName': floorName,
      }),
    );
    if (r.statusCode == 200) {
      final created = StockBatchSessionModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(r.body) as Map),
      );
      activeBatch = created;
      await fetchBatches();
      return created;
    }
    return null;
  }

  void selectActiveBatch(StockBatchSessionModel? batch) {
    activeBatch = batch;
    notifyListeners();
  }

  Future<void> closeBatch(String batchId) async {
    await _client.patch(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/batches/$batchId/close'),
      headers: _headers(jsonBody: false),
    );
    if (activeBatch?.id == batchId) activeBatch = null;
    await fetchBatches();
  }

  Future<StockBatchSessionModel?> reopenBatch(String batchId) async {
    try {
      final r = await _client.patch(
        Uri.parse(
          '${ApiConstants.baseUrl}/api/v1/owner/batches/$batchId/reopen',
        ),
        headers: _headers(jsonBody: false),
      );
      if (r.statusCode == 200) {
        final reopened = StockBatchSessionModel.fromJson(
          Map<String, dynamic>.from(jsonDecode(r.body) as Map),
        );
        activeBatch = reopened;
        await fetchBatches();
        return reopened;
      }
    } catch (e) {
      debugPrint('Reopen batch notice: $e');
    }
    return null;
  }

  // â”€â”€â”€ Invoice Templates â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<void> fetchInvoiceTemplates() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/invoice-templates'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      invoiceTemplates
        ..clear()
        ..addAll(
          list.map(
            (e) => InvoiceTemplateConfigModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
      stockRowsRevision += 1;
      notifyListeners();
    }
  }

  Future<bool> saveInvoiceTemplate(InvoiceTemplateConfigModel cfg) async {
    final r = await _client.put(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/invoice-templates'),
      headers: _headers(),
      body: jsonEncode(cfg.toJson()),
    );
    if (r.statusCode == 200) {
      await fetchInvoiceTemplates();
      return true;
    }
    return false;
  }

  // â”€â”€â”€ Staff Permissions â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<void> fetchStaffPermissions({String? currentUserPhone}) async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/staff/permissions'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      staffProfiles
        ..clear()
        ..addAll(
          list.map(
            (e) => StaffPermissionProfileModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
      if (currentUserPhone != null && currentUserPhone.isNotEmpty) {
        final role = (TokenManager.getRole() ?? '').toLowerCase();
        if (role == 'admin') {
          currentStaffProfile = null;
        } else {
          final cleanDigits = currentUserPhone.replaceAll(RegExp(r'\D'), '');
          currentStaffProfile = cleanDigits.isEmpty
              ? null
              : staffProfiles
                    .where(
                      (s) => s.phone
                          .replaceAll(RegExp(r'\D'), '')
                          .endsWith(cleanDigits),
                    )
                    .firstOrNull;
        }
      }
      notifyListeners();
    }
  }

  Future<bool> upsertStaffProfile({
    String? userId,
    required String userName,
    required String phone,
    String email = '',
    required String roleLabel,
    String branchFloor = '',
    bool isActive = true,
    required Map<String, Map<String, bool>> permissions,
  }) async {
    final r = await _client.put(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/staff/permissions'),
      headers: _headers(),
      body: jsonEncode({
        if (userId != null && userId.isNotEmpty) 'userId': userId,
        'userName': userName,
        'phone': phone,
        'email': email,
        'roleLabel': roleLabel,
        'branchFloor': branchFloor,
        'isActive': isActive,
        'permissions': permissions,
      }),
    );
    if (r.statusCode == 200) {
      await fetchStaffPermissions();
      return true;
    }
    return false;
  }

  // â”€â”€â”€ Daily Metal + Purity Rates â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<void> fetchGoldRates() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/gold-rates'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      goldRates
        ..clear()
        ..addAll(
          list.map(
            (e) => GoldRateMatrixEntry.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
      stockRowsRevision += 1;
      notifyListeners();
    }
  }

  GoldRateMatrixEntry? latestRateEntryFor(String metal, String purity) {
    final m = metal.trim().toLowerCase();
    final p = purity.trim().toLowerCase();

    GoldRateMatrixEntry? newest(Iterable<GoldRateMatrixEntry> rates) {
      GoldRateMatrixEntry? result;
      for (final rate in rates) {
        if (result == null || rate.effectiveAt.isAfter(result.effectiveAt)) {
          result = rate;
        }
      }
      return result;
    }

    final exact = newest(
      goldRates.where(
        (rate) =>
            rate.metal.trim().toLowerCase() == m &&
            rate.karat.trim().toLowerCase() == p,
      ),
    );
    if (exact != null) return exact;

    return newest(
      goldRates.where((rate) => rate.metal.trim().toLowerCase() == m),
    );
  }

  double? latestRateFor(String metal, String purity) =>
      latestRateEntryFor(metal, purity)?.ratePerGram;

  double? currentStockValuation(ErpStockRowModel row) {
    final rate = latestRateFor(row.metal, row.purity);
    if (rate == null || rate <= 0) return null;

    final netWeight = row.netWeightGrams.clamp(0.0, 999999.0).toDouble();
    final effectiveMetalWeight = netWeight * (1 + row.wastagePercent / 100);
    final metalValue = effectiveMetalWeight * rate;
    final makingCharge = switch (row.makingChargeKind.trim().toLowerCase()) {
      'flat' => row.makingChargeValue,
      'percent' => metalValue * (row.makingChargeValue / 100),
      _ => netWeight * row.makingChargeValue,
    };

    return metalValue + makingCharge + row.stoneValue;
  }

  Future<bool> addGoldRate({
    required String metal,
    required String karat,
    required double ratePerGram,
  }) async {
    final r = await _client.post(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/gold-rates'),
      headers: _headers(),
      body: jsonEncode({
        'metal': metal,
        'karat': karat,
        'ratePerGram': ratePerGram,
        'source': 'manual',
      }),
    );
    if (r.statusCode == 200) {
      await Future.wait([fetchGoldRates(), fetchStockRows()]);
      return true;
    }
    return false;
  }

  Future<bool> deleteGoldRate(String id) async {
    try {
      await BackendSessionService.ensureFreshToken();
      final r = await _client.delete(
        Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/gold-rates/$id'),
        headers: _headers(jsonBody: false),
      );
      if (_isDeleteSuccess(r.statusCode)) {
        goldRates.removeWhere((g) => g.id == id);
        lastError = null;
        notifyListeners();
        await Future.wait([fetchGoldRates(), fetchStockRows()]);
        return true;
      }
      lastError = _parseDeleteError(
        r.statusCode,
        r.body,
        'Could not delete gold rate right now. Please try again.',
      );
      notifyListeners();
    } catch (_) {
      lastError = 'Unable to reach the server to delete gold rate.';
      notifyListeners();
    }
    return false;
  }

  // â”€â”€â”€ Workshop Management â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<void> fetchKaarigars() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/workshop/kaarigars'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      kaarigars
        ..clear()
        ..addAll(
          list.map(
            (e) =>
                ErpKaarigarModel.fromJson(Map<String, dynamic>.from(e as Map)),
          ),
        );
      stockRowsRevision += 1;
      notifyListeners();
    }
  }

  Future<void> fetchMyKaarigarProfile() => _coalesceLoad('kaarigar_me', () async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/kaarigar/me'),
      headers: _headers(jsonBody: false),
    );
    kaarigars.clear();
    if (r.statusCode == 200) {
      kaarigars.add(
        ErpKaarigarModel.fromJson(
          Map<String, dynamic>.from(jsonDecode(r.body) as Map),
        ),
      );
      kaarigarProfileError = null;
    } else {
      final body = r.statusCode == 404 && r.body.isNotEmpty
          ? jsonDecode(r.body)
          : null;
      kaarigarProfileError = r.statusCode == 404 && body is Map
          ? (body['message'] ??
                    'No active kaarigar profile is linked to this account.')
                .toString()
          : 'Unable to load your kaarigar profile (HTTP ${r.statusCode}).';
    }
    notifyListeners();
  });

  Future<bool> saveKaarigar({
    String? id,
    required String name,
    required String phone,
    String email = '',
    String workshopName = '',
    String specialty = '',
    double wastageAllowancePct = 2.0,
    double ratePerGram = 0,
    bool isActive = true,
    ErpKaarigarVisibility? visibility,
  }) async {
    final r = await _client.post(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/workshop/kaarigars'),
      headers: _headers(),
      body: jsonEncode({
        if (id != null && id.isNotEmpty) 'id': id,
        'name': name,
        'phone': phone,
        'email': email,
        'workshopName': workshopName,
        'specialty': specialty,
        'wastageAllowancePct': wastageAllowancePct,
        'ratePerGram': ratePerGram,
        'isActive': isActive,
        if (visibility != null) 'visibility': visibility.toJson(),
      }),
    );
    if (r.statusCode == 200) {
      await fetchKaarigars();
      return true;
    }
    return false;
  }

  Future<bool> deleteKaarigar(String id) async {
    try {
      await BackendSessionService.ensureFreshToken();
      final r = await _client.delete(
        Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/workshop/kaarigars/$id'),
        headers: _headers(jsonBody: false),
      );
      if (_isDeleteSuccess(r.statusCode)) {
        kaarigars.removeWhere((k) => k.id == id);
        lastError = null;
        notifyListeners();
        await fetchKaarigars();
        return true;
      }
      lastError = _parseDeleteError(
        r.statusCode,
        r.body,
        'Could not delete kaarigar. They may have active workshop orders.',
      );
      notifyListeners();
    } catch (_) {
      lastError = 'Unable to reach the server to delete this kaarigar.';
      notifyListeners();
    }
    return false;
  }

  Future<void> fetchWorkshopOrders() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/workshop/orders'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      workshopOrders
        ..clear()
        ..addAll(
          list.map(
            (e) => WorkshopOrderModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
      stockRowsRevision += 1;
      notifyListeners();
    }
  }

  Future<void> fetchMyWorkshopOrders() => _coalesceLoad(
    'kaarigar_orders',
    () async {
      final r = await _client.get(
        Uri.parse('${ApiConstants.baseUrl}/api/v1/kaarigar/my-orders'),
        headers: _headers(jsonBody: false),
      );
      workshopOrders.clear();
      if (r.statusCode == 200) {
        final list = jsonDecode(r.body) as List;
        workshopOrders.addAll(
          list.map(
            (e) =>
                WorkshopOrderModel.fromJson(Map<String, dynamic>.from(e as Map)),
          ),
        );
        kaarigarOrdersError = null;
      } else {
        kaarigarOrdersError =
            'Unable to load your workshop orders (HTTP ${r.statusCode}).';
      }
      notifyListeners();
    },
  );

  Future<void> fetchMyConsumptionLogs() => _coalesceLoad(
    'kaarigar_logs',
    () async {
      final r = await _client.get(
        Uri.parse('${ApiConstants.baseUrl}/api/v1/kaarigar/my-consumption-logs'),
        headers: _headers(jsonBody: false),
      );
      if (r.statusCode == 200) {
        final list = jsonDecode(r.body) as List;
        consumptionLogs
          ..clear()
          ..addAll(
            list.map(
              (e) => WorkshopConsumptionModel.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            ),
          );
        stockRowsRevision += 1;
        notifyListeners();
      }
    },
  );

  Future<void> fetchMyKaarigarPayments() => _coalesceLoad(
    'kaarigar_payments',
    () async {
      final r = await _client.get(
        Uri.parse('${ApiConstants.baseUrl}/api/v1/kaarigar/my-payments'),
        headers: _headers(jsonBody: false),
      );
      if (r.statusCode == 200) {
        final list = jsonDecode(r.body) as List;
        kaarigarPayments
          ..clear()
          ..addAll(
            list.map(
              (e) => KaarigarPaymentModel.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            ),
          );
        stockRowsRevision += 1;
        notifyListeners();
      }
    },
  );

  Future<WorkshopOrderModel?> createWorkshopOrder({
    String? customerOrderId,
    String customerName = '',
    required String kaarigarId,
    String kaarigarName = '',
    String metal = '',
    String purity = '',
    String hsnCode = '',
    DateTime? dueDate,
    DateTime? revisedDate,
    String notes = '',
    List<WorkshopMaterialModel> materials = const [],
    List<String> images = const [],
    List<String> videos = const [],
  }) async {
    final r = await _client.post(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/workshop/orders'),
      headers: _headers(),
      body: jsonEncode({
        if (customerOrderId != null && customerOrderId.isNotEmpty)
          'customerOrderId': customerOrderId,
        'customerName': customerName,
        'kaarigarId': kaarigarId,
        'kaarigarName': kaarigarName,
        'metal': metal,
        'purity': purity,
        'hsnCode': hsnCode,
        if (dueDate != null) 'dueDate': dueDate.toUtc().toIso8601String(),
        if (revisedDate != null)
          'revisedDate': revisedDate.toUtc().toIso8601String(),
        'notes': notes,
        'materials': materials.map((m) => m.toJson()).toList(),
        'images': images,
        'videos': videos,
      }),
    );
    if (r.statusCode == 200) {
      await Future.wait([
        fetchWorkshopOrders(),
        fetchCustomerOrders(),
        fetchEligibleBillingOrders(),
      ]);
      return WorkshopOrderModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(r.body) as Map),
      );
    }
    return null;
  }

  Future<bool> updateWorkshopSchedule({
    required String orderId,
    DateTime? expectedDate,
    DateTime? revisedDate,
  }) async {
    final response = await _client.patch(
      Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/owner/workshop/orders/$orderId/schedule',
      ),
      headers: _headers(),
      body: jsonEncode({
        'expectedDate': expectedDate?.toUtc().toIso8601String(),
        'revisedDate': revisedDate?.toUtc().toIso8601String(),
      }),
    );
    if (response.statusCode != 200) return false;
    final updated = WorkshopOrderModel.fromJson(
      Map<String, dynamic>.from(jsonDecode(response.body) as Map),
    );
    _upsertWorkshopOrder(updated);
    return true;
  }

  Future<void> fetchUnstockedOrders() async {
    final r = await _client.get(
      Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/owner/workshop/unstocked-orders',
      ),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      unstockedOrders
        ..clear()
        ..addAll(
          list.map(
            (e) => UnstockedWorkshopOrderModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
      stockRowsRevision += 1;
      notifyListeners();
    }
  }

  Future<void> fetchConsumptionLogs() async {
    final r = await _client.get(
      Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/owner/workshop/consumption-logs',
      ),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      consumptionLogs
        ..clear()
        ..addAll(
          list.map(
            (e) => WorkshopConsumptionModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
      stockRowsRevision += 1;
      notifyListeners();
    }
  }

  Future<bool> consumeWorkshopOrder({
    required String workshopOrderId,
    required Map<String, dynamic> payload,
  }) async {
    final r = await _client.post(
      Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/owner/workshop/orders/$workshopOrderId/consume',
      ),
      headers: _headers(),
      body: jsonEncode(payload),
    );
    if (r.statusCode == 200) {
      await Future.wait([
        fetchWorkshopOrders(),
        fetchUnstockedOrders(),
        fetchConsumptionLogs(),
        fetchKaarigars(),
        fetchCustomerOrders(),
        fetchEligibleBillingOrders(),
      ]);
      return true;
    }
    return false;
  }

  Future<void> fetchKaarigarPayments() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/workshop/payments'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      kaarigarPayments
        ..clear()
        ..addAll(
          list.map(
            (e) => KaarigarPaymentModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
      stockRowsRevision += 1;
      notifyListeners();
    }
  }

  Future<bool> recordKaarigarPayment(Map<String, dynamic> payload) async {
    final r = await _client.post(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/workshop/payments'),
      headers: _headers(),
      body: jsonEncode(payload),
    );
    if (r.statusCode == 200) {
      await Future.wait([fetchKaarigarPayments(), fetchKaarigars()]);
      return true;
    }
    return false;
  }

  // â”€â”€â”€ Customers & Orders / Reservations â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<void> fetchErpCustomers() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/erp-customers'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      erpCustomers
        ..clear()
        ..addAll(
          list.map(
            (e) =>
                ErpCustomerModel.fromJson(Map<String, dynamic>.from(e as Map)),
          ),
        );
      stockRowsRevision += 1;
      notifyListeners();
    }
  }

  Future<bool> saveErpCustomer(Map<String, dynamic> payload) async {
    final r = await _client.post(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/erp-customers'),
      headers: _headers(),
      body: jsonEncode(payload),
    );
    if (r.statusCode == 200) {
      lastError = null;
      await fetchErpCustomers();
      return true;
    }
    lastError = _errorMessage(r);
    notifyListeners();
    return false;
  }

  /// Turns a problem+json body into a message the owner can act on instead of
  /// a bare "Failed".
  String _errorMessage(http.Response r) {
    if (r.statusCode == 401 || r.statusCode == 403) {
      return 'Your owner session has expired. Please sign in again.';
    }
    try {
      final decoded = jsonDecode(r.body);
      if (decoded is Map) {
        final detail = decoded['detail']?.toString();
        if (detail != null && detail.trim().isNotEmpty) return detail.trim();
        final title = decoded['title']?.toString();
        if (title != null && title.trim().isNotEmpty) return title.trim();
      }
    } catch (_) {}
    return 'Request failed (HTTP ${r.statusCode}).';
  }

  Future<void> fetchCustomerOrders() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/customer-orders'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      customerOrders
        ..clear()
        ..addAll(
          list.map(
            (e) => ErpCustomerOrderModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
      stockRowsRevision += 1;
      notifyListeners();
    }
  }

  Future<void> fetchMyCustomerOrders() async {
    final response = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/customer/my-erp-orders'),
      headers: _headers(jsonBody: false),
    );
    if (response.statusCode != 200) return;
    final list = jsonDecode(response.body) as List;
    customerOrders
      ..clear()
      ..addAll(
        list.map(
          (raw) => ErpCustomerOrderModel.fromJson(
            Map<String, dynamic>.from(raw as Map),
          ),
        ),
      );
    _syncMyPaymentsFromOrders();
    notifyListeners();
  }

  Future<void> fetchMyPayments() async {
    final response = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/customer/my-payments'),
      headers: _headers(jsonBody: false),
    );
    if (response.statusCode != 200) return;
    final list = jsonDecode(response.body) as List;
    myPayments
      ..clear()
      ..addAll(
        list.map(
          (raw) => CustomerPaymentLogModel.fromJson(
            Map<String, dynamic>.from(raw as Map),
          ),
        ),
      );
    notifyListeners();
  }

  Future<List<CustomerPaymentLogModel>> fetchMyOrderPayments(
    String orderId,
  ) async {
    final response = await _client.get(
      Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/customer/my-erp-orders/$orderId/payments',
      ),
      headers: _headers(jsonBody: false),
    );
    if (response.statusCode != 200) return const [];
    final list = jsonDecode(response.body) as List;
    final logs = list
        .map(
          (raw) => CustomerPaymentLogModel.fromJson(
            Map<String, dynamic>.from(raw as Map),
          ),
        )
        .toList();
    for (final log in logs) {
      myPayments.removeWhere((p) => p.id == log.id);
      myPayments.add(log);
    }
    myPayments.sort((a, b) => b.paidAt.compareTo(a.paidAt));
    notifyListeners();
    return logs;
  }

  void _syncMyPaymentsFromOrders() {
    for (final order in customerOrders) {
      for (final log in order.payments) {
        myPayments.removeWhere((p) => p.id == log.id);
        myPayments.add(log);
      }
    }
    myPayments.sort((a, b) => b.paidAt.compareTo(a.paidAt));
  }

  Future<ErpCustomerOrderModel?> createCustomerOrder(
    Map<String, dynamic> payload,
  ) async {
    final r = await _client.post(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/customer-orders'),
      headers: _headers(),
      body: jsonEncode(payload),
    );
    if (r.statusCode == 200) {
      await Future.wait([
        fetchCustomerOrders(),
        fetchEligibleBillingOrders(),
        fetchStockRows(),
      ]);
      return ErpCustomerOrderModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(r.body) as Map),
      );
    }
    return null;
  }

  Future<ErpCustomerOrderModel?> updateCustomerOrderDelivery({
    required ErpCustomerOrderModel order,
    DateTime? expectedDeliveryDate,
    DateTime? revisedDeliveryDate,
    List<({String itemId, int deliveredQuantity})>? items,
  }) async {
    final orderId = order.id.trim();
    if (!RegExp(
      r'^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$',
    ).hasMatch(orderId)) {
      lastError = orderId.isEmpty
          ? 'This customer order is missing its ID. Refresh the orders list before updating delivery.'
          : 'This customer order has an invalid ID. Refresh the orders list before updating delivery.';
      notifyListeners();
      return null;
    }

    final response = await _client.patch(
      Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/owner/customer-orders/$orderId/delivery',
      ),
      headers: _headers(),
      body: jsonEncode({
        'expectedDeliveryDate': expectedDeliveryDate?.toUtc().toIso8601String(),
        'revisedDeliveryDate': revisedDeliveryDate?.toUtc().toIso8601String(),
        if (items != null)
          'items': [
            for (final item in items)
              {
                'itemId': item.itemId,
                'deliveredQuantity': item.deliveredQuantity,
              },
          ],
      }),
    );
    if (response.statusCode != 200) {
      lastError = _errorMessage(response);
      notifyListeners();
      return null;
    }
    lastError = null;
    final updated = ErpCustomerOrderModel.fromJson(
      Map<String, dynamic>.from(jsonDecode(response.body) as Map),
    );
    _upsertCustomerOrder(updated);
    return updated;
  }

  Future<bool> updateCustomerOrderStatus({
    required String orderId,
    required String status,
    DateTime? expectedDeliveryDate,
    DateTime? revisedDeliveryDate,
  }) async {
    final id = orderId.trim();
    if (!RegExp(
      r'^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$',
    ).hasMatch(id)) {
      lastError =
          'This customer order has no valid ID. Refresh the orders list and try again.';
      notifyListeners();
      return false;
    }

    final response = await _client.patch(
      Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/owner/customer-orders/$id/status',
      ),
      headers: _headers(),
      body: jsonEncode({
        'status': status,
        if (expectedDeliveryDate != null)
          'expectedDeliveryDate': expectedDeliveryDate
              .toUtc()
              .toIso8601String(),
        if (revisedDeliveryDate != null)
          'revisedDeliveryDate': revisedDeliveryDate.toUtc().toIso8601String(),
      }),
    );
    if (response.statusCode != 200) {
      lastError = _errorMessage(response);
      notifyListeners();
      return false;
    }

    lastError = null;
    final updated = ErpCustomerOrderModel.fromJson(
      Map<String, dynamic>.from(jsonDecode(response.body) as Map),
    );
    _upsertCustomerOrder(updated);
    return true;
  }

  Future<bool> updateCustomerOrder({
    required String orderId,
    String? rateMode,
    double? lockedRatePerGram,
    double? estimatedTotal,
    DateTime? dueDate,
    DateTime? expectedDeliveryDate,
    DateTime? revisedDeliveryDate,
    bool clearDueDate = false,
    bool clearExpectedDeliveryDate = false,
    bool clearRevisedDeliveryDate = false,
    String? notes,
    List<String> addProductIds = const [],
    List<String> removeProductIds = const [],
  }) async {
    final cleanId = orderId.trim();
    if (cleanId.isEmpty) {
      lastError = 'Missing customer order ID.';
      notifyListeners();
      return false;
    }
    final response = await _client.patch(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/customer-orders/$cleanId'),
      headers: _headers(),
      body: jsonEncode({
        if (rateMode != null) 'rateMode': rateMode,
        if (lockedRatePerGram != null) 'lockedRatePerGram': lockedRatePerGram,
        if (estimatedTotal != null) 'estimatedTotal': estimatedTotal,
        if (dueDate != null) 'dueDate': dueDate.toUtc().toIso8601String(),
        if (expectedDeliveryDate != null)
          'expectedDeliveryDate': expectedDeliveryDate.toUtc().toIso8601String(),
        if (revisedDeliveryDate != null)
          'revisedDeliveryDate': revisedDeliveryDate.toUtc().toIso8601String(),
        'clearDueDate': clearDueDate,
        'clearExpectedDeliveryDate': clearExpectedDeliveryDate,
        'clearRevisedDeliveryDate': clearRevisedDeliveryDate,
        if (notes != null) 'notes': notes,
        if (addProductIds.isNotEmpty) 'addProductIds': addProductIds,
        if (removeProductIds.isNotEmpty) 'removeProductIds': removeProductIds,
      }),
    );
    if (response.statusCode != 200) {
      lastError = _errorMessage(response);
      notifyListeners();
      return false;
    }
    lastError = null;
    final updated = ErpCustomerOrderModel.fromJson(
      Map<String, dynamic>.from(jsonDecode(response.body) as Map),
    );
    _upsertCustomerOrder(updated);
    if (addProductIds.isNotEmpty || removeProductIds.isNotEmpty) {
      await Future.wait([fetchStockRows(), fetchEligibleBillingOrders()]);
    }
    return true;
  }

  Future<bool> recordCustomerPayment(
    String orderId,
    Map<String, dynamic> payload,
  ) async {
    final r = await _client.post(
      Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/owner/customer-orders/$orderId/payments',
      ),
      headers: _headers(),
      body: jsonEncode(payload),
    );
    if (r.statusCode == 200) {
      await Future.wait([fetchCustomerOrders(), fetchEligibleBillingOrders()]);
      return true;
    }
    return false;
  }

  // â”€â”€â”€ Billing POS & Sales Returns â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<void> fetchEligibleBillingOrders() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/billing/eligible-orders'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      eligibleBillingOrders
        ..clear()
        ..addAll(
          list.map(
            (e) => ErpCustomerOrderModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
      stockRowsRevision += 1;
      notifyListeners();
    }
  }

  Future<bool> detachReservedItem(
    String orderId,
    String productId, {
    String reason = '',
  }) async {
    final r = await _client.post(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/billing/detach-item'),
      headers: _headers(),
      body: jsonEncode({
        'orderId': orderId,
        'productId': productId,
        'reason': reason,
      }),
    );
    if (r.statusCode == 200) {
      await Future.wait([
        fetchCustomerOrders(),
        fetchEligibleBillingOrders(),
        fetchStockRows(),
      ]);
      return true;
    }
    return false;
  }

  Future<CustomInvoiceModel?> completeBilling(
    Map<String, dynamic> payload,
  ) async {
    final r = await _client.post(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/billing/complete'),
      headers: _headers(),
      body: jsonEncode(payload),
    );
    if (r.statusCode == 200) {
      await Future.wait([
        fetchBillingHistory(),
        fetchCustomerOrders(),
        fetchEligibleBillingOrders(),
        fetchCustomInvoices(),
        fetchStockRows(),
      ]);
      return CustomInvoiceModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(r.body) as Map),
      );
    }
    return null;
  }

  Future<void> fetchBillingHistory() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/billing/history'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      billingHistory
        ..clear()
        ..addAll(
          list.map(
            (e) => CustomInvoiceModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
      stockRowsRevision += 1;
      notifyListeners();
    }
  }

  Future<void> fetchSalesReturns() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/billing/returns'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      salesReturns
        ..clear()
        ..addAll(
          list.map(
            (e) =>
                SalesReturnModel.fromJson(Map<String, dynamic>.from(e as Map)),
          ),
        );
      stockRowsRevision += 1;
      notifyListeners();
    }
  }

  Future<bool> createSalesReturn(Map<String, dynamic> payload) async {
    final r = await _client.post(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/billing/returns'),
      headers: _headers(),
      body: jsonEncode(payload),
    );
    if (r.statusCode == 200) {
      await Future.wait([
        fetchSalesReturns(),
        fetchStockRows(),
        fetchCustomInvoices(),
      ]);
      return true;
    }
    return false;
  }

  // â”€â”€â”€ Universal Invoices, Stock Rows, Reports & Excel Bulk Import â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<void> fetchCustomInvoices() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/invoices'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      customInvoices
        ..clear()
        ..addAll(
          list.map(
            (e) => CustomInvoiceModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
      stockRowsRevision += 1;
      notifyListeners();
    }
  }

  Future<CustomInvoiceModel?> createCustomInvoice(
    Map<String, dynamic> payload,
  ) async {
    final r = await _client.post(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/invoices'),
      headers: _headers(),
      body: jsonEncode(payload),
    );
    if (r.statusCode == 200) {
      await fetchCustomInvoices();
      return CustomInvoiceModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(r.body) as Map),
      );
    }
    return null;
  }

  Future<void> fetchStockRows() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/stock'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      stockRows
        ..clear()
        ..addAll(
          list.map(
            (e) =>
                ErpStockRowModel.fromJson(Map<String, dynamic>.from(e as Map)),
          ),
        );
      stockRowsRevision += 1;
      notifyListeners();
    }
  }

  // â”€â”€â”€ Delivery Options â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  Future<void> fetchDeliveryOptions() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/delivery-options'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      deliveryOptions
        ..clear()
        ..addAll(
          list.map(
            (e) => DeliveryOptionModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
      stockRowsRevision += 1;
      notifyListeners();
    }
  }

  Future<DeliveryOptionModel?> saveDeliveryOption({
    String? id,
    required String name,
    required String description,
    required int daysMin,
    required int daysMax,
    required double baseFee,
    required double freeShippingThreshold,
    bool isActive = true,
    bool isDefault = false,
    int sortOrder = 0,
    String iconName = 'local_shipping',
  }) async {
    final r = await _client.post(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/delivery-options'),
      headers: _headers(),
      body: jsonEncode({
        if (id != null && id.isNotEmpty) 'id': id,
        'name': name,
        'description': description,
        'daysMin': daysMin,
        'daysMax': daysMax,
        'baseFee': baseFee,
        'freeShippingThreshold': freeShippingThreshold,
        'isActive': isActive,
        'isDefault': isDefault,
        'sortOrder': sortOrder,
        'iconName': iconName,
      }),
    );
    if (r.statusCode == 200) {
      await fetchDeliveryOptions();
      return DeliveryOptionModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(r.body) as Map),
      );
    }
    return null;
  }

  Future<bool> deleteDeliveryOption(String id) async {
    try {
      await BackendSessionService.ensureFreshToken();
      final r = await _client.delete(
        Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/delivery-options/$id'),
        headers: _headers(jsonBody: false),
      );
      if (_isDeleteSuccess(r.statusCode)) {
        deliveryOptions.removeWhere((o) => o.id == id);
        lastError = null;
        notifyListeners();
        await fetchDeliveryOptions();
        return true;
      }
      lastError = _parseDeleteError(
        r.statusCode,
        r.body,
        'Could not delete delivery option right now.',
      );
      notifyListeners();
    } catch (_) {
      lastError = 'Unable to reach the server to delete delivery option.';
      notifyListeners();
    }
    return false;
  }

  void handleRealtimeEvent(
    Map<String, dynamic> event, {
    required bool isOwner,
    bool isKaarigar = false,
  }) {
    if (event['type'] is! String || event['payload'] is! Map) {
      return;
    }

    final type = event['type'] as String;
    const customerEvents = {
      'erp.customer_order.created',
      'erp.customer_order.updated',
      'erp.customer_order.delivery.updated',
      'erp.customer_order.payment.recorded',
      'order.created',
      'order.updated',
      'erp.billing.completed',
      'company.settings.updated',
      'master.gold_rate.created',
      'master.gold_rate.deleted',
      'stock.changed',
      'erp.custom_order.created',
      'erp.custom_order.updated',
      'erp.custom_order.status.updated',
      'erp.delivery.due_alert',
      'erp.transport_stock.created',
      'erp.transport_stock.updated',
      'erp.transport_stock.status.updated',
      'erp.order.packed',
      'erp.order.shipped',
      'erp.order.out_for_delivery',
      'erp.order.delivered',
      'erp.delivery_option.created',
      'erp.delivery_option.updated',
      'erp.delivery_option.deleted',
    };
    const kaarigarEvents = {
      'workshop.kaarigar.upserted',
      'workshop.kaarigar.deleted',
      'workshop.order.created',
      'workshop.order.status.updated',
      'workshop.order.deleted',
      'workshop.order.consumed',
      'workshop.order.schedule.updated',
      'workshop.payment.created',
      'company.settings.updated',
      'master.gold_rate.created',
      'master.gold_rate.deleted',
      'stock.changed',
      'erp.transport_stock.created',
      'erp.transport_stock.updated',
      'erp.transport_stock.status.updated',
      'erp.delivery_option.created',
      'erp.delivery_option.updated',
      'erp.delivery_option.deleted',
    };
    if (!isOwner &&
        !(isKaarigar && kaarigarEvents.contains(type)) &&
        !customerEvents.contains(type)) {
      return;
    }

    final payload = Map<String, dynamic>.from(event['payload'] as Map);
    final productId = (payload['productId'] ?? payload['id'])?.toString();

    switch (type) {
      case 'erp.customer_order.created':
      case 'erp.customer_order.updated':
      case 'erp.customer_order.delivery.updated':
        final rawOrder = payload['order'];
        if (rawOrder is! Map) return;
        _upsertCustomerOrder(
          ErpCustomerOrderModel.fromJson(Map<String, dynamic>.from(rawOrder)),
        );
        break;
      case 'order.created':
      case 'order.updated':
        final rawOrder = payload['order'];
        if (rawOrder is Map) {
          final orderMap = Map<String, dynamic>.from(rawOrder);
          final rawTotal = orderMap['total'];
          final rawSub = orderMap['subtotal'];
          final rawTax = orderMap['tax'];
          // Checkout emits total/subtotal/tax in minor paise while ERP expects INR rupees.
          final synthesized = <String, dynamic>{
            'id': (orderMap['id'] ?? payload['orderId'] ?? '').toString(),
            'orderNumber':
                (orderMap['orderNumber'] ?? payload['orderNumber'] ?? '')
                    .toString(),
            'customerId': (orderMap['customerId'] ?? '').toString(),
            'customerName': (orderMap['customerName'] ?? 'Customer').toString(),
            'customerPhone': (orderMap['customerPhone'] ?? '').toString(),
            'orderKind': 'online',
            'status': (orderMap['status'] ?? payload['status'] ?? 'placed')
                .toString(),
            'paymentStatus':
                (orderMap['paymentStatus'] ?? payload['paymentStatus'] ?? 'pending')
                    .toString(),
            'subtotal': rawSub is num ? rawSub / 100.0 : 0.0,
            'tax': rawTax is num ? rawTax / 100.0 : 0.0,
            'total': rawTotal is num ? rawTotal / 100.0 : 0.0,
            'placedAt':
                (orderMap['placedAt'] ?? DateTime.now().toIso8601String())
                    .toString(),
            'items': orderMap['items'] ?? const <Map<String, dynamic>>[],
          };
          _upsertCustomerOrder(ErpCustomerOrderModel.fromJson(synthesized));
        }
        if (isOwner) {
          unawaited(fetchCustomerOrders());
        }
        break;
      case 'company.settings.updated':
        final rawSettings = payload['settings'];
        if (rawSettings is! Map) return;
        companySettings = CompanySettingsModel.fromJson(
          Map<String, dynamic>.from(rawSettings),
        );
        notifyListeners();
        break;
      case 'company.sku_batch.updated':
        final rawConfig = payload['config'];
        if (rawConfig is! Map) return;
        skuBatchConfig = SkuBatchConfigModel.fromJson(
          Map<String, dynamic>.from(rawConfig),
        );
        notifyListeners();
        break;
      case 'company.batch.created':
        final rawBatch = payload['batch'];
        if (rawBatch is! Map) return;
        final batch = StockBatchSessionModel.fromJson(
          Map<String, dynamic>.from(rawBatch),
        );
        batches.removeWhere((item) => item.id == batch.id);
        batches.insert(0, batch);
        activeBatch ??= batch;
        notifyListeners();
        break;
      case 'company.batch.closed':
        final batchId = payload['id']?.toString();
        if (batchId == null) return;
        final index = batches.indexWhere((item) => item.id == batchId);
        if (index != -1) {
          final batch = batches[index];
          batches[index] = StockBatchSessionModel(
            id: batch.id,
            batchNumber: batch.batchNumber,
            batchLabel: batch.batchLabel,
            sourceMode: batch.sourceMode,
            status: 'closed',
            floorName: batch.floorName,
            createdByName: batch.createdByName,
            startedAt: batch.startedAt,
            closedAt: DateTime.now(),
            itemCount: batch.itemCount,
            totalGrossGrams: batch.totalGrossGrams,
            totalNetGrams: batch.totalNetGrams,
          );
        }
        if (activeBatch?.id == batchId) activeBatch = null;
        notifyListeners();
        break;
      case 'company.invoice_template.updated':
        final rawTemplate = payload['template'];
        if (rawTemplate is! Map) return;
        final template = InvoiceTemplateConfigModel.fromJson(
          Map<String, dynamic>.from(rawTemplate),
        );
        invoiceTemplates.removeWhere(
          (item) => item.docType == template.docType,
        );
        invoiceTemplates.add(template);
        notifyListeners();
        break;
      case 'company.staff_permissions.updated':
        final rawProfile = payload['profile'];
        if (rawProfile is! Map) return;
        final profile = StaffPermissionProfileModel.fromJson(
          Map<String, dynamic>.from(rawProfile),
        );
        staffProfiles.removeWhere((item) => item.userId == profile.userId);
        staffProfiles.add(profile);
        if (currentStaffProfile?.userId == profile.userId) {
          currentStaffProfile = profile;
        }
        notifyListeners();
        break;
      case 'workshop.kaarigar.upserted':
        final rawKaarigar = payload['kaarigar'];
        if (rawKaarigar is! Map) return;
        final kaarigar = ErpKaarigarModel.fromJson(
          Map<String, dynamic>.from(rawKaarigar),
        );
        kaarigars.removeWhere((item) => item.id == kaarigar.id);
        kaarigars.insert(0, kaarigar);
        notifyListeners();
        break;
      case 'workshop.kaarigar.deleted':
        final kaarigarId = payload['id']?.toString();
        if (kaarigarId == null) return;
        kaarigars.removeWhere((item) => item.id == kaarigarId);
        notifyListeners();
        break;
      case 'workshop.order.deleted':
        final deletedId = payload['id']?.toString();
        if (deletedId == null) return;
        workshopOrders.removeWhere((item) => item.id == deletedId);
        notifyListeners();
        break;
      case 'workshop.order.created':
      case 'workshop.order.status.updated':
      case 'workshop.order.consumed':
      case 'workshop.order.schedule.updated':
        final rawOrder = payload['order'];
        if (rawOrder is! Map) return;
        final order = WorkshopOrderModel.fromJson(
          Map<String, dynamic>.from(rawOrder),
        );
        if (isKaarigar &&
            kaarigars.isNotEmpty &&
            !kaarigars.any((k) => k.id == order.kaarigarId)) {
          return;
        }
        _upsertWorkshopOrder(order);
        if (type == 'workshop.order.consumed') {
          final rawConsumption = payload['consumption'];
          if (rawConsumption is Map) {
            final consumption = WorkshopConsumptionModel.fromJson(
              Map<String, dynamic>.from(rawConsumption),
            );
            consumptionLogs.removeWhere((item) => item.id == consumption.id);
            consumptionLogs.insert(0, consumption);
          }
          final rawUnstockedOrder = payload['unstockedOrder'];
          unstockedOrders.removeWhere(
            (item) => item.workshopOrderId == order.id,
          );
          if (rawUnstockedOrder is Map) {
            unstockedOrders.insert(
              0,
              UnstockedWorkshopOrderModel.fromJson(
                Map<String, dynamic>.from(rawUnstockedOrder),
              ),
            );
          }
          final rawKaarigar = payload['kaarigar'];
          if (rawKaarigar is Map) {
            final kaarigar = ErpKaarigarModel.fromJson(
              Map<String, dynamic>.from(rawKaarigar),
            );
            kaarigars.removeWhere((item) => item.id == kaarigar.id);
            kaarigars.insert(0, kaarigar);
          }
        }
        if (type != 'workshop.order.schedule.updated') notifyListeners();
        break;
      case 'workshop.payment.created':
        final rawPayment = payload['payment'];
        if (rawPayment is! Map) return;
        final payment = KaarigarPaymentModel.fromJson(
          Map<String, dynamic>.from(rawPayment),
        );
        if (isKaarigar &&
            kaarigars.isNotEmpty &&
            !kaarigars.any((k) => k.id == payment.kaarigarId)) {
          return;
        }
        kaarigarPayments.removeWhere((item) => item.id == payment.id);
        kaarigarPayments.insert(0, payment);
        final rawPaidKaarigar = payload['kaarigar'];
        if (rawPaidKaarigar is Map) {
          final kaarigar = ErpKaarigarModel.fromJson(
            Map<String, dynamic>.from(rawPaidKaarigar),
          );
          kaarigars.removeWhere((item) => item.id == kaarigar.id);
          kaarigars.insert(0, kaarigar);
        }
        notifyListeners();
        break;
      case 'erp.customer.upserted':
        final rawCustomer = payload['customer'];
        if (rawCustomer is! Map) return;
        final customer = ErpCustomerModel.fromJson(
          Map<String, dynamic>.from(rawCustomer),
        );
        erpCustomers.removeWhere((item) => item.id == customer.id);
        erpCustomers.insert(0, customer);
        notifyListeners();
        break;
      case 'erp.customer.deleted':
        final customerId = payload['id']?.toString();
        if (customerId == null) return;
        erpCustomers.removeWhere((item) => item.id == customerId);
        notifyListeners();
        break;
      case 'erp.customer_order.payment.recorded':
        final rawOrder = payload['order'];
        if (rawOrder is! Map) return;
        _applyCustomerOrderSnapshot(
          ErpCustomerOrderModel.fromJson(Map<String, dynamic>.from(rawOrder)),
        );
        break;
      case 'erp.billing.item.detached':
        final rawOrder = payload['order'];
        if (rawOrder is Map) {
          _applyCustomerOrderSnapshot(
            ErpCustomerOrderModel.fromJson(Map<String, dynamic>.from(rawOrder)),
          );
        }
        final detachedProductId = payload['productId']?.toString();
        if (detachedProductId != null) {
          final index = stockRows.indexWhere(
            (row) => row.id == detachedProductId,
          );
          if (index != -1) {
            stockRows[index] = stockRows[index].copyWith(
              stockStatus: 'available',
              onHand: 1,
            );
          }
        }

        notifyListeners();
        break;
      case 'erp.billing.completed':
        final rawInvoice = payload['invoice'];
        if (rawInvoice is Map) {
          final invoice = CustomInvoiceModel.fromJson(
            Map<String, dynamic>.from(rawInvoice),
          );
          billingHistory.removeWhere((item) => item.id == invoice.id);
          billingHistory.insert(0, invoice);
          customInvoices.removeWhere((item) => item.id == invoice.id);
          customInvoices.insert(0, invoice);
        }
        final rawOrder = payload['order'];
        if (rawOrder is Map) {
          _applyCustomerOrderSnapshot(
            ErpCustomerOrderModel.fromJson(Map<String, dynamic>.from(rawOrder)),
          );
        }
        final rawProductIds = payload['productIds'];
        if (rawProductIds is List) {
          for (final rawId in rawProductIds) {
            final id = rawId.toString();
            final index = stockRows.indexWhere((row) => row.id == id);
            if (index != -1) {
              stockRows[index] = stockRows[index].copyWith(
                stockStatus: 'sold',
                onHand: 0,
              );
            }
          }
        }
        notifyListeners();
        break;
      case 'erp.sales_return.created':
        final rawReturn = payload['salesReturn'];
        if (rawReturn is! Map) return;
        final salesReturn = SalesReturnModel.fromJson(
          Map<String, dynamic>.from(rawReturn),
        );
        salesReturns.removeWhere((item) => item.id == salesReturn.id);
        salesReturns.insert(0, salesReturn);
        notifyListeners();
        break;
      case 'erp.invoice.created':
        final rawInvoice = payload['invoice'];
        if (rawInvoice is! Map) return;
        final invoice = CustomInvoiceModel.fromJson(
          Map<String, dynamic>.from(rawInvoice),
        );
        customInvoices.removeWhere((item) => item.id == invoice.id);
        customInvoices.insert(0, invoice);
        notifyListeners();
        break;
      case 'stock.changed':
        final onHand = payload['onHand'] ?? payload['availableStock'];
        if (productId == null || onHand is! num) return;
        final index = stockRows.indexWhere((row) => row.id == productId);
        if (index == -1) return;
        stockRows[index] = stockRows[index].copyWith(
          onHand: onHand.toInt(),
          stockStatus: payload['stockStatus']?.toString(),
        );
        notifyListeners();
        break;
      case 'owner.product.created':
      case 'owner.product.updated':
        final rawProduct = payload['product'];
        if (rawProduct is! Map) return;
        final product = Map<String, dynamic>.from(rawProduct);
        final id = (product['id'] ?? productId)?.toString();
        if (id == null) return;
        final index = stockRows.indexWhere((row) => row.id == id);
        final stock =
            (product['onHand'] as num?)?.toInt() ??
            (product['stock'] as num?)?.toInt() ??
            0;
        if (index != -1) {
          stockRows[index] = stockRows[index].copyWith(
            onHand: stock,
            isPublished: product['isPublished'] as bool?,
            backendVersion: (product['version'] as num?)?.toInt(),
            imageMediaId: product['imageMediaId']?.toString(),
          );
        } else {
          stockRows.insert(
            0,
            ErpStockRowModel(
              id: id,
              sku: (product['sku'] ?? '').toString(),
              name: (product['name'] ?? '').toString(),
              metal: (product['metal'] ?? '').toString(),
              purity: (product['purity'] ?? '').toString(),
              brandName: (product['brand'] ?? '').toString(),
              categoryName: (product['category'] ?? '').toString(),
              price: (product['price'] as num?)?.toDouble() ?? 0,
              mrp: (product['mrp'] as num?)?.toDouble() ?? 0,
              onHand: stock,
              isPublished: product['isPublished'] as bool? ?? true,
              backendVersion: (product['version'] as num?)?.toInt(),
              imageMediaId: product['imageMediaId']?.toString(),
              createdAt:
                  DateTime.tryParse(product['createdAt']?.toString() ?? '') ??
                  DateTime.now(),
            ),
          );
        }
        final sourceConsumptionId = product['sourceConsumptionId']?.toString();
        if (sourceConsumptionId != null && sourceConsumptionId.isNotEmpty) {
          for (var i = unstockedOrders.length - 1; i >= 0; i--) {
            final u = unstockedOrders[i];
            final remaining = u.unstockedItems
                .where((c) => c.id != sourceConsumptionId)
                .toList();
            if (remaining.length != u.unstockedItems.length) {
              if (remaining.isEmpty) {
                unstockedOrders.removeAt(i);
              } else {
                unstockedOrders[i] = UnstockedWorkshopOrderModel(
                  workshopOrderId: u.workshopOrderId,
                  orderNumber: u.orderNumber,
                  customerOrderId: u.customerOrderId,
                  customerName: u.customerName,
                  kaarigarName: u.kaarigarName,
                  status: u.status,
                  unstockedItems: remaining,
                );
              }
            }
          }
        }
        notifyListeners();
        break;
      case 'owner.product.deleted':
        if (productId == null) return;
        stockRows.removeWhere((row) => row.id == productId);
        notifyListeners();
        break;
      case 'master.gold_rate.created':
        final rawRate = payload['rate'];
        if (rawRate is! Map) return;
        final rate = GoldRateMatrixEntry.fromJson(
          Map<String, dynamic>.from(rawRate),
        );
        final index = goldRates.indexWhere((item) => item.id == rate.id);
        if (index == -1) {
          goldRates.insert(0, rate);
        } else {
          goldRates[index] = rate;
        }
        notifyListeners();
        break;
      case 'master.gold_rate.deleted':
        final rateId = payload['id']?.toString();
        if (rateId == null) return;
        goldRates.removeWhere((rate) => rate.id == rateId);
        notifyListeners();
        break;
      // â”€â”€â”€ Custom Orders â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
      case 'erp.custom_order.created':
      case 'erp.custom_order.updated':
      case 'erp.custom_order.status.updated':
        final rawCustomOrder = payload['customOrder'];
        if (rawCustomOrder is! Map) return;
        final customOrder = CustomOrderModel.fromJson(
          Map<String, dynamic>.from(rawCustomOrder),
        );
        _upsertCustomOrder(customOrder);
        break;
      case 'erp.delivery.due_alert':
        final rawAlerts = payload['alerts'];
        if (rawAlerts is List) {
          deliveryDueAlerts
            ..clear()
            ..addAll(
              rawAlerts.whereType<Map>().map(
                (a) => DeliveryDueAlertModel.fromJson(
                  Map<String, dynamic>.from(a),
                ),
              ),
            );
          notifyListeners();
        }
        break;
      // â”€â”€â”€ Transport Stocks â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
      case 'erp.transport_stock.created':
      case 'erp.transport_stock.updated':
      case 'erp.transport_stock.status.updated':
        final rawTransportStock = payload['transportStock'];
        if (rawTransportStock is! Map) return;
        final transportStock = TransportStockModel.fromJson(
          Map<String, dynamic>.from(rawTransportStock),
        );
        _upsertTransportStock(transportStock);
        break;
      // â”€â”€â”€ Delivery Options â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
      case 'erp.delivery_option.created':
      case 'erp.delivery_option.updated':
        final rawDeliveryOption = payload['deliveryOption'];
        if (rawDeliveryOption is! Map) return;
        final deliveryOption = DeliveryOptionModel.fromJson(
          Map<String, dynamic>.from(rawDeliveryOption),
        );
        _upsertDeliveryOption(deliveryOption);
        break;
      case 'erp.delivery_option.deleted':
        final deliveryOptionId = payload['id']?.toString();
        if (deliveryOptionId == null) return;
        deliveryOptions.removeWhere((item) => item.id == deliveryOptionId);
        notifyListeners();
        break;
    }
  }

  void _applyCustomerOrderSnapshot(ErpCustomerOrderModel order) {
    customerOrders.removeWhere((item) => item.id == order.id);
    customerOrders.insert(0, order);
    _syncMyPaymentsFromOrders();
    eligibleBillingOrders.removeWhere((item) => item.id == order.id);
    if (order.allItemsReceived &&
        order.status != 'cancelled' &&
        order.status != 'returned' &&
        order.billedAt == null) {
      eligibleBillingOrders.insert(0, order);
    }
    notifyListeners();
  }

  void _upsertWorkshopOrder(WorkshopOrderModel order) {
    if (order.id.trim().isEmpty) return;
    workshopOrders.removeWhere((item) => item.id == order.id);
    workshopOrders.insert(0, order);
    notifyListeners();
  }

  void _upsertCustomerOrder(ErpCustomerOrderModel order) {
    customerOrders.removeWhere((item) => item.id == order.id);
    customerOrders.insert(0, order);
    eligibleBillingOrders.removeWhere((item) => item.id == order.id);
    if (order.allItemsReceived &&
        order.status != 'cancelled' &&
        order.status != 'returned' &&
        order.billedAt == null) {
      eligibleBillingOrders.insert(0, order);
    }
    notifyListeners();
  }

  void _upsertDeliveryOption(DeliveryOptionModel option) {
    deliveryOptions.removeWhere((item) => item.id == option.id);
    deliveryOptions.insert(0, option);
    notifyListeners();
  }

  Future<List<Map<String, dynamic>>> fetchReport(String key) async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/reports/$key'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> importExcel(
    String entity,
    List<Map<String, dynamic>> rows,
  ) async {
    final r = await _client.post(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/import/$entity'),
      headers: _headers(),
      body: jsonEncode({'rows': rows}),
    );
    if (r.statusCode == 200) {
      return Map<String, dynamic>.from(jsonDecode(r.body) as Map);
    }
    return {
      'imported': 0,
      'failed': rows.length,
      'errors': ['HTTP ${r.statusCode}'],
    };
  }

  // â”€â”€â”€ Transport Stock / Shipment Tracking â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  final List<TransportStockModel> transportStocks = [];

  Future<void> fetchTransportStocks() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/transport-stocks'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      transportStocks
        ..clear()
        ..addAll(
          list.map(
            (e) => TransportStockModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
      stockRowsRevision += 1;
      notifyListeners();
    }
  }

  Future<TransportStockModel?> createTransportStock({
    String? customerOrderId,
    String? customerOrderNumber,
    String? workshopOrderId,
    String? workshopOrderNumber,
    required String customerName,
    required String customerPhone,
    required String customerAddress,
    String? assignedDriverName,
    String? assignedDriverPhone,
    String? vehicleNumber,
    String? transporterName,
    String? trackingNumber,
    String? ewayBillNumber,
    required List<TransportStockItem> items,
    double totalWeightGrams = 0,
    double totalValue = 0,
    String? notes,
  }) async {
    final r = await _client.post(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/transport-stocks'),
      headers: _headers(),
      body: jsonEncode({
        if (customerOrderId != null && customerOrderId.isNotEmpty)
          'customerOrderId': customerOrderId,
        if (customerOrderNumber != null && customerOrderNumber.isNotEmpty)
          'customerOrderNumber': customerOrderNumber,
        if (workshopOrderId != null && workshopOrderId.isNotEmpty)
          'workshopOrderId': workshopOrderId,
        if (workshopOrderNumber != null && workshopOrderNumber.isNotEmpty)
          'workshopOrderNumber': workshopOrderNumber,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'customerAddress': customerAddress,
        if (assignedDriverName != null)
          'assignedDriverName': assignedDriverName,
        if (assignedDriverPhone != null)
          'assignedDriverPhone': assignedDriverPhone,
        if (vehicleNumber != null) 'vehicleNumber': vehicleNumber,
        if (transporterName != null) 'transporterName': transporterName,
        if (trackingNumber != null) 'trackingNumber': trackingNumber,
        if (ewayBillNumber != null) 'ewayBillNumber': ewayBillNumber,
        'items': items.map((i) => i.toJson()).toList(),
        'totalWeightGrams': totalWeightGrams,
        'totalValue': totalValue,
        if (notes != null) 'notes': notes,
      }),
    );
      if (r.statusCode >= 200 && r.statusCode < 300) {
        lastError = null;
        final created = TransportStockModel.fromJson(
          Map<String, dynamic>.from(jsonDecode(r.body) as Map),
        );
        _upsertTransportStock(created);
        return created;
      }
      lastError = _parseDeleteError(
        r.statusCode,
        r.body,
        'Could not create transport record (HTTP ${r.statusCode}).',
      );
      notifyListeners();
      return null;
  }

  Future<bool> updateTransportStockStatus({
    required String transportId,
    required TransportStockStatus status,
    String? trackingNumber,
    String? ewayBillNumber,
  }) async {
    final response = await _client.patch(
      Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/owner/transport-stocks/$transportId/status',
      ),
      headers: _headers(),
      body: jsonEncode({
        'status': status.name,
        if (trackingNumber != null) 'trackingNumber': trackingNumber,
        if (ewayBillNumber != null) 'ewayBillNumber': ewayBillNumber,
      }),
    );
    if (response.statusCode != 200) return false;
    final updated = TransportStockModel.fromJson(
      Map<String, dynamic>.from(jsonDecode(response.body) as Map),
    );
    _upsertTransportStock(updated);
    return true;
  }

  void _upsertTransportStock(TransportStockModel stock) {
    transportStocks.removeWhere((item) => item.id == stock.id);
    transportStocks.insert(0, stock);
    notifyListeners();
  }

  // â”€â”€â”€ Custom Orders (Customer-created) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  final List<CustomOrderModel> customOrders = [];

  Future<void> fetchCustomOrders() async {
    final r = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/custom-orders'),
      headers: _headers(jsonBody: false),
    );
    if (r.statusCode == 200) {
      final list = jsonDecode(r.body) as List;
      customOrders
        ..clear()
        ..addAll(
          list.map(
            (e) =>
                CustomOrderModel.fromJson(Map<String, dynamic>.from(e as Map)),
          ),
        );
      stockRowsRevision += 1;
      notifyListeners();
    }
  }

  Future<void> fetchMyCustomOrders() async {
    final response = await _client.get(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/customer/my-custom-orders'),
      headers: _headers(jsonBody: false),
    );
    if (response.statusCode != 200) return;
    final list = jsonDecode(response.body) as List;
    customOrders
      ..clear()
      ..addAll(
        list.map(
          (raw) =>
              CustomOrderModel.fromJson(Map<String, dynamic>.from(raw as Map)),
        ),
      );
    notifyListeners();
  }

  Future<CustomOrderModel?> createCustomOrder({
    required String customerId,
    required String customerName,
    required String customerPhone,
    required List<CustomOrderItem> items,
    double? estimatedTotal,
    DateTime? expectedDeliveryDate,
    DateTime? revisedDeliveryDate,
  }) async {
    final r = await _client.post(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/customer/custom-orders'),
      headers: _headers(),
      body: jsonEncode({
        'customerId': customerId,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'items': items.map((i) => i.toJson()).toList(),
        if (estimatedTotal != null) 'estimatedTotal': estimatedTotal,
        if (expectedDeliveryDate != null)
          'expectedDeliveryDate': expectedDeliveryDate
              .toUtc()
              .toIso8601String(),
        if (revisedDeliveryDate != null)
          'revisedDeliveryDate': revisedDeliveryDate
              .toUtc()
              .toIso8601String(),
      }),
    );
    if (r.statusCode == 200 || r.statusCode == 201) {
      lastError = null;
      await fetchMyCustomOrders();
      return CustomOrderModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(r.body) as Map),
      );
    }
    lastError = 'Failed to create custom order (${r.statusCode})';
    notifyListeners();
    return null;
  }

  Future<bool> updateCustomOrderStatus({
    required String customOrderId,
    required CustomOrderStatus status,
    String? reviewNotes,
    String? assignedShopOrderId,
    DateTime? expectedDeliveryDate,
    DateTime? revisedDeliveryDate,
  }) async {
    final response = await _client.patch(
      Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/owner/custom-orders/$customOrderId/status',
      ),
      headers: _headers(),
      body: jsonEncode({
        'status': status.wireName,
        if (reviewNotes != null) 'reviewNotes': reviewNotes,
        if (assignedShopOrderId != null)
          'assignedShopOrderId': assignedShopOrderId,
        if (expectedDeliveryDate != null)
          'expectedDeliveryDate': expectedDeliveryDate
              .toUtc()
              .toIso8601String(),
        if (revisedDeliveryDate != null)
          'revisedDeliveryDate': revisedDeliveryDate.toUtc().toIso8601String(),
      }),
    );
    if (response.statusCode != 200) return false;
    final updated = CustomOrderModel.fromJson(
      Map<String, dynamic>.from(jsonDecode(response.body) as Map),
    );
    _upsertCustomOrder(updated);
    return true;
  }

  Future<List<DeliveryDueAlertModel>> checkDeliveryDueAlerts({
    int lookaheadDays = 2,
    bool broadcast = true,
  }) async {
    try {
      final r = await _client.post(
        Uri.parse(
          '${ApiConstants.baseUrl}/api/v1/owner/erp/delivery-alerts/check?lookaheadDays=$lookaheadDays&broadcast=$broadcast',
        ),
        headers: _headers(),
      );
      if (r.statusCode == 200) {
        final decoded = jsonDecode(r.body);
        if (decoded is List) {
          deliveryDueAlerts
            ..clear()
            ..addAll(
              decoded.whereType<Map>().map(
                (raw) => DeliveryDueAlertModel.fromJson(
                  Map<String, dynamic>.from(raw),
                ),
              ),
            );
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('Delivery alert check notice: $e');
    }
    return List.unmodifiable(deliveryDueAlerts);
  }

  void _upsertCustomOrder(CustomOrderModel order) {
    customOrders.removeWhere((item) => item.id == order.id);
    customOrders.insert(0, order);
    notifyListeners();
  }

  // â”€â”€â”€ Enhanced Workshop Order Management â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<bool> updateWorkshopOrderStatus({
    required String orderId,
    required WorkshopOrderStatus status,
    DateTime? dueDate,
    DateTime? revisedDate,
    String? notes,
    List<String> images = const [],
    List<String> videos = const [],
    bool asKaarigar = false,
  }) async {
    final cleanId = orderId.trim();
    if (cleanId.isEmpty) {
      lastError = 'Missing workshop order ID â€” please refresh and try again.';
      notifyListeners();
      return false;
    }
    final endpoint = asKaarigar
        ? '${ApiConstants.baseUrl}/api/v1/kaarigar/my-orders/$cleanId/status'
        : '${ApiConstants.baseUrl}/api/v1/owner/workshop/orders/$cleanId/status';
    final response = await _client.patch(
      Uri.parse(endpoint),
      headers: _headers(),
      body: jsonEncode({
        'status': status.backendName,
        if (dueDate != null) 'dueDate': dueDate.toUtc().toIso8601String(),
        if (revisedDate != null)
          'revisedDate': revisedDate.toUtc().toIso8601String(),
        if (notes != null) 'notes': notes,
        'images': images,
        'videos': videos,
      }),
    );
    if (response.statusCode != 200) return false;
    final decoded = jsonDecode(response.body);
    if (decoded is Map && decoded.containsKey('orderNumber')) {
      final updated = WorkshopOrderModel.fromJson(
        Map<String, dynamic>.from(decoded),
      );
      _upsertWorkshopOrder(updated);
    } else if (asKaarigar) {
      await fetchMyWorkshopOrders();
    } else {
      await fetchWorkshopOrders();
    }
    return true;
  }

  Future<bool> updateWorkshopOrder({
    required String orderId,
    required WorkshopOrderStatus status,
    required String kaarigarId,
    String? kaarigarName,
    String? customerOrderId,
    String? customOrderId,
    bool clearCustomerOrderLink = false,
    bool clearCustomOrderLink = false,
    String? customerName,
    String metal = '',
    String purity = '',
    String hsnCode = '',
    DateTime? dueDate,
    DateTime? revisedDate,
    bool clearDueDate = false,
    bool clearRevisedDate = false,
    String? notes,
    List<WorkshopMaterialModel>? materials,
    List<String> images = const [],
    List<String> videos = const [],
  }) async {
    final cleanId = orderId.trim();
    if (cleanId.isEmpty) {
      lastError = 'Missing workshop order ID â€” please refresh and try again.';
      notifyListeners();
      return false;
    }
    final response = await _client.patch(
      Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/workshop/orders/$cleanId'),
      headers: _headers(),
      body: jsonEncode({
        'status': status.backendName,
        'kaarigarId': kaarigarId,
        if (kaarigarName != null) 'kaarigarName': kaarigarName,
        if (customerOrderId != null && customerOrderId.isNotEmpty)
          'customerOrderId': customerOrderId,
        if (customOrderId != null && customOrderId.isNotEmpty)
          'customOrderId': customOrderId,
        'clearCustomerOrderLink': clearCustomerOrderLink,
        'clearCustomOrderLink': clearCustomOrderLink,
        if (customerName != null) 'customerName': customerName,
        'metal': metal,
        'purity': purity,
        'hsnCode': hsnCode,
        if (dueDate != null) 'dueDate': dueDate.toUtc().toIso8601String(),
        if (revisedDate != null)
          'revisedDate': revisedDate.toUtc().toIso8601String(),
        'clearDueDate': clearDueDate,
        'clearRevisedDate': clearRevisedDate,
        if (notes != null) 'notes': notes,
        if (materials != null)
          'materials': materials.map((m) => m.toJson()).toList(),
        'images': images,
        'videos': videos,
      }),
    );
    if (response.statusCode != 200) {
      lastError = _errorMessage(response);
      notifyListeners();
      return false;
    }
    lastError = null;
    final decoded = jsonDecode(response.body);
    if (decoded is Map && decoded.containsKey('orderNumber')) {
      final updated = WorkshopOrderModel.fromJson(
        Map<String, dynamic>.from(decoded),
      );
      _upsertWorkshopOrder(updated);
    } else {
      await fetchWorkshopOrders();
    }
    if (customOrderId != null || clearCustomOrderLink) {
      await fetchCustomOrders();
    }
    return true;
  }

  Future<WorkshopOrderModel?> createWorkshopOrderFromCustomOrder({
    required String customOrderId,
    required String kaarigarId,
    required String kaarigarName,
    String metal = '',
    String purity = '',
    String hsnCode = '',
    DateTime? dueDate,
    DateTime? revisedDate,
    String notes = '',
    List<WorkshopMaterialModel> materials = const [],
    List<String> images = const [],
    List<String> videos = const [],
  }) async {
    final customOrder = customOrders
        .where((o) => o.id == customOrderId)
        .firstOrNull;
    if (customOrder == null) return null;
    if (customOrder.isConverted ||
        workshopOrders.any(
          (wo) => wo.customOrderId == customOrderId && wo.status != 'cancelled',
        )) {
      lastError =
          'Custom order ${customOrder.customOrderNumber} is already converted to a shop order.';
      notifyListeners();
      return null;
    }

    final r = await _client.post(
      Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/owner/workshop/orders/from-custom-order',
      ),
      headers: _headers(),
      body: jsonEncode({
        'customOrderId': customOrderId,
        'customerName': customOrder.customerName,
        'kaarigarId': kaarigarId,
        'kaarigarName': kaarigarName,
        'metal': metal,
        'purity': purity,
        'hsnCode': hsnCode,
        if (dueDate != null) 'dueDate': dueDate.toUtc().toIso8601String(),
        if (revisedDate != null)
          'revisedDate': revisedDate.toUtc().toIso8601String(),
        'notes': notes,
        'materials': materials.map((m) => m.toJson()).toList(),
        if (images.isNotEmpty) 'images': images,
        if (videos.isNotEmpty) 'videos': videos,
      }),
    );
    if (r.statusCode == 200) {
      lastError = null;
      await Future.wait([fetchWorkshopOrders(), fetchCustomOrders()]);
      return WorkshopOrderModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(r.body) as Map),
      );
    }
    if (r.statusCode == 409) {
      lastError =
          'This custom order has already been converted to a shop order.';
    } else {
      lastError = 'Failed to create shop order (${r.statusCode})';
    }
    notifyListeners();
    return null;
  }

  // â”€â”€â”€ Kaarigar Consumption / Material Receipt â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<bool> submitWorkshopConsumption({
    required String workshopOrderId,
    required String kaarigarId,
    required String consumedByName,
    required String consumptionType, // 'partial' | 'full' | 'full_complete'
    required List<WorkshopConsumptionModel> items,
    bool asKaarigar = true,
  }) async {
    final r = await _client.post(
      Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/kaarigar/workshop-orders/$workshopOrderId/consumption',
      ),
      headers: _headers(),
      body: jsonEncode({
        'kaarigarId': kaarigarId,
        'consumedByName': consumedByName,
        'consumptionType': consumptionType,
        'items': items.map((i) => i.toJson()).toList(),
      }),
    );
    if (r.statusCode == 200) {
      if (asKaarigar) {
        await Future.wait([
          fetchMyWorkshopOrders(),
          fetchMyConsumptionLogs(),
          fetchMyKaarigarProfile(),
        ]);
      } else {
        await Future.wait([fetchWorkshopOrders(), fetchUnstockedOrders()]);
      }
      return true;
    }
    return false;
  }

  Future<bool> uploadConsumptionImages({
    required String consumptionId,
    required List<String> imageMediaIds,
  }) async {
    final r = await _client.post(
      Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/kaarigar/consumption/$consumptionId/images',
      ),
      headers: _headers(),
      body: jsonEncode({'imageMediaIds': imageMediaIds}),
    );
    return r.statusCode == 200;
  }

  // â”€â”€â”€ Stock Creation from Workshop Completion â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<ErpStockRowModel?> createStockFromWorkshopOrder({
    required String workshopOrderId,
    required String customerName,
    required List<WorkshopConsumptionModel> completedItems,
  }) async {
    final r = await _client.post(
      Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/owner/stock/from-workshop-order',
      ),
      headers: _headers(),
      body: jsonEncode({
        'workshopOrderId': workshopOrderId,
        'customerName': customerName,
        'items': completedItems.map((i) => i.toJson()).toList(),
      }),
    );
    if (r.statusCode == 200) {
      await fetchStockRows();
      return ErpStockRowModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(r.body) as Map),
      );
    }
    return null;
  }

  // â”€â”€â”€ Delete Workshop Order â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  Future<bool> deleteWorkshopOrder(String orderId) async {
    try {
      await BackendSessionService.ensureFreshToken();
      final response = await _client.delete(
        Uri.parse(
          '${ApiConstants.baseUrl}/api/v1/owner/workshop/orders/$orderId',
        ),
        headers: _headers(),
      );
      if (_isDeleteSuccess(response.statusCode)) {
        workshopOrders.removeWhere((o) => o.id == orderId);
        lastError = null;
        notifyListeners();
        return true;
      }
      lastError = _parseDeleteError(
        response.statusCode,
        response.body,
        'Could not delete workshop order right now.',
      );
      notifyListeners();
    } catch (_) {
      lastError = 'Unable to reach the server to delete workshop order.';
      notifyListeners();
    }
    return false;
  }


    @override
  void dispose() {
    _client.close();
    super.dispose();
  }
}


