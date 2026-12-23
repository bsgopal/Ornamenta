import 'dart:convert';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'package:common_widgets/common_widgets.dart';

import '../../../core/business_config.dart';
import '../../../core/models/erp_models.dart';
import '../../../core/models/user.dart';
import '../../../core/models/saved_address.dart';
import '../../../core/pricing.dart';
import '../../../core/net/authed_client.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/services/customer_address_service.dart';
import '../../../core/services/app_issue_reporter.dart';
import '../../../core/ui_messages.dart';
import '../../../services/api_constants.dart';
import '../../../services/backend_session_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../../config/providers/business_config_provider.dart';
import '../../cart/widgets/order_summary.dart';

/// Checkout follows a four-step customer flow: address, delivery, payment,
/// review. Compact viewports get a progress stepper with a
/// collapsible summary pinned on top; desktop keeps the stepper as an
/// accordion with a sticky ORDER SUMMARY beside it.
///
/// Every step reads from the cart and the store, so totals can never drift
/// from what is charged, and validation never clears what the shopper typed.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key, this.addressService});

  final CustomerAddressService? addressService;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  static const _titles = ['Address', 'Delivery', 'Payment', 'Review'];

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const _payments = <({String name, IconData icon, String note})>[
    (name: 'UPI', icon: Icons.payment, note: 'PhonePe, GPay, Paytm'),
    (
      name: 'Credit/Debit Card',
      icon: Icons.credit_card,
      note: 'Visa, Mastercard, RuPay',
    ),
    (
      name: 'Net Banking',
      icon: Icons.account_balance,
      note: 'All banks / RTGS / NEFT',
    ),
    (
      name: 'Cash on Delivery',
      icon: Icons.money,
      note: 'Pay upon insured inspection',
    ),
  ];

  int _step = 0;
  int _selectedAddress = -1;
  int _deliveryOption = 0;
  String _paymentMethod = 'UPI';
  bool _addingAddress = false;
  bool _editingDelivery = false;
  bool _loadingAddresses = false;
  bool _hasRequestedAddresses = false;
  bool _savingAddress = false;
  bool _placingOrder = false;
  int _orderStage = 0;
  String _addressType = 'Home';
  Map<String, String> _errors = const {};
  String? _addressLoadError;
  String? _orderErrorMessage;
  String? _promoError;
  String? _pendingIdempotencyKey;
  final List<SavedAddress> _addresses = [];

  static String _generateIdempotencyKey() {
    final rng = math.Random.secure();
    String hex(int count) => List.generate(
      count,
      (_) => rng.nextInt(16).toRadixString(16),
    ).join();
    final variant = (8 + rng.nextInt(4)).toRadixString(16);
    return '${hex(8)}-${hex(4)}-4${hex(3)}-$variant${hex(3)}-${hex(12)}';
  }

  late final CustomerAddressService _addressService;
  late final StreamSubscription<Map<String, dynamic>>
  _addressRealtimeSubscription;

  bool get _shouldLoadAddresses =>
      widget.addressService != null ||
      !context.read<CommerceStore>().seedDemoData;

  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _pincode = TextEditingController();
  final _address = TextEditingController();
  final _addressLine2 = TextEditingController();
  final _landmark = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _stateCode = TextEditingController();
  final _gst = TextEditingController();
  final _promoController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _addressService = widget.addressService ?? CustomerAddressService();
    _addressRealtimeSubscription = CustomerAddressService.realtimeEvents.listen(
      _applyRealtimeAddress,
    );
    final signedUser = context.read<AuthProvider>().user;
    if (signedUser != null) {
      _hasRequestedAddresses = true;
      if (_shouldLoadAddresses) _loadAddresses();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final router = GoRouter.maybeOf(context);
      if (router != null && context.read<CommerceStore>().cart.isEmpty) {
        router.go('/cart');
      }
    });
  }

  @override
  void dispose() {
    _addressRealtimeSubscription.cancel();
    _name.dispose();
    _phone.dispose();
    _pincode.dispose();
    _address.dispose();
    _addressLine2.dispose();
    _landmark.dispose();
    _city.dispose();
    _state.dispose();
    _stateCode.dispose();
    _gst.dispose();
    _promoController.dispose();
    super.dispose();
  }

  void _applyRealtimeAddress(Map<String, dynamic> event) {
    final type = event['type'];
    final payload = event['payload'];
    if (type is! String || payload is! Map || !mounted) return;
    final data = Map<String, dynamic>.from(payload);
    final selectedId =
        _selectedAddress >= 0 && _selectedAddress < _addresses.length
        ? _addresses[_selectedAddress].id
        : null;

    setState(() {
      if (type == 'address.deleted') {
        final id = data['addressId']?.toString();
        if (id == null) return;
        _addresses.removeWhere((address) => address.id == id);
      } else if (type == 'address.created' || type == 'address.updated') {
        final rawAddress = data['address'];
        if (rawAddress is! Map) return;
        final address = SavedAddress.fromJson(
          Map<String, dynamic>.from(rawAddress),
        );
        if (address.isDefault) {
          for (var i = 0; i < _addresses.length; i++) {
            _addresses[i] = _addresses[i].copyWith(isDefault: false);
          }
        }
        final index = _addresses.indexWhere((item) => item.id == address.id);
        if (index == -1) {
          _addresses.add(address);
        } else {
          _addresses[index] = address;
        }
      } else {
        return;
      }

      _selectedAddress = _addresses.indexWhere(
        (address) => address.id == selectedId,
      );
      if (_selectedAddress == -1 && _addresses.isNotEmpty) {
        _selectedAddress = _addresses.indexWhere(
          (address) => address.isDefault,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    final store = context.watch<CommerceStore>();
    final user = context.watch<AuthProvider>().user;
    if (user != null && !_hasRequestedAddresses) {
      _hasRequestedAddresses = true;
      if (_shouldLoadAddresses) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _loadAddresses();
        });
      }
    }

    if (store.cart.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Checkout', style: TextStyle(fontSize: 18)),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.shopping_bag_outlined,
                  size: 58,
                  color: Colors.grey[300],
                ),
                const SizedBox(height: 16),
                const Text('Nothing to check out'),
                const SizedBox(height: 8),
                Text(
                  'Add a product to your bag first.',
                  style: TextStyle(fontSize: 13, color: AppPalette.textMuted),
                ),
                const SizedBox(height: 20),
                AppButton(
                  text: 'Browse products',
                  color: config.primaryColor,
                  onPressed: () => context.go('/app'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Scaffold(
          backgroundColor: const Color(0xFFFAF9F6),
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            title: const Text(
              'Checkout',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1F2A2E),
              ),
            ),
          ),
          body: Responsive.isDesktop(context)
              ? _desktop(context, config, store, user)
              : _compact(context, config, store, user),
        ),
        if (_placingOrder)
          Positioned.fill(child: _OrderPlacementOverlay(stage: _orderStage)),
      ],
    );
  }

  // ------------------------------------------------------------- layouts

  Widget _compact(
    BuildContext context,
    BusinessConfig config,
    CommerceStore store,
    AppUser? user,
  ) {
    return Column(
      children: [
        _StepIndicator(current: _step),
        ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          title: Text(
            'Order summary',
            style: AppTypography.subtitle.copyWith(fontSize: 14),
          ),
          subtitle: Text(
            '${store.cartCount} item(s)',
            style: AppTypography.caption.copyWith(
              color: AppPalette.textSecondary,
            ),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: _summaryBody(context, config, store),
            ),
          ],
        ),
        const Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            key: ValueKey(_step),
            padding: Responsive.padding(context),
            child: _stepBody(context, config, store, _step),
          ),
        ),
        _bottomBar(context, config, store, user),
      ],
    );
  }

  Widget _desktop(
    BuildContext context,
    BusinessConfig config,
    CommerceStore store,
    AppUser? user,
  ) {
    final totals = store.cartTotals;
    final showPrice = config.rules.showPrices;
    final selectedAddr =
        _selectedAddress >= 0 && _selectedAddress < _addresses.length
        ? _addresses[_selectedAddress]
        : null;
    final canPlaceOrder = !_placingOrder && !store.cartHasUnavailableItems;

    BoxDecoration cardBox() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFE5E7E4)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0A0D5C58),
          blurRadius: 16,
          offset: Offset(0, 6),
        ),
      ],
    );

    Widget totalRow(String label, String value, {Color? valueColor}) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13.5,
              color: Color(0xFF5F6B70),
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              color: valueColor ?? const Color(0xFF1F2A2E),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );

    void handleApplyPromo() {
      final code = _promoController.text.trim();
      if (code.isEmpty) {
        setState(() => _promoError = 'Enter a promo code');
        return;
      }
      final ok = store.applyCoupon(code);
      setState(() {
        _promoError = ok ? null : 'Invalid or ineligible promo code';
        if (ok) _promoController.clear();
      });
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1440),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // LEFT COLUMN: Delivery Information + Review Items
              Expanded(
                flex: 7,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_orderErrorMessage != null) ...[
                      _OrderErrorNotice(message: _orderErrorMessage!),
                      const SizedBox(height: 16),
                    ],
                    // 1. Delivery Information card
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: cardBox(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Delivery information',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1F2A2E),
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => setState(() {
                                  _editingDelivery = !_editingDelivery;
                                  if (_editingDelivery && _addresses.isEmpty) {
                                    _addingAddress = true;
                                  }
                                }),
                                icon: Icon(
                                  _editingDelivery
                                      ? Icons.check_rounded
                                      : Icons.edit_outlined,
                                  size: 15,
                                  color: const Color(0xFF08524F),
                                ),
                                label: Text(
                                  _editingDelivery ? 'Done' : 'Edit',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF08524F),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (!_editingDelivery && selectedAddr != null)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE8F6F5),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: const Color(0xFFC5E3E0),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.location_on_rounded,
                                    color: Color(0xFF0B6E6A),
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Delivery to · ${selectedAddr.name}',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF1F2A2E),
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        'Phone: ${selectedAddr.phone}',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: Color(0xFF5F6B70),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        selectedAddr.formattedAddress,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: Color(0xFF5F6B70),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          else
                            _addressStep(context, config),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    // 2. Review items card (with − qty + stepper)
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: cardBox(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Review your items',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1F2A2E),
                                  ),
                                ),
                              ),
                              Text(
                                '${store.cartCount} item(s)',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF08524F),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          for (final line in store.cart)
                            Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFAF9F6),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFFE5E7E4),
                                ),
                              ),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: SizedBox(
                                      width: 64,
                                      height: 64,
                                      child: line.images.isEmpty
                                          ? const ColoredBox(
                                              color: Color(0xFFE8F6F5),
                                              child: Icon(
                                                Icons.diamond_outlined,
                                                color: Color(0xFF0B6E6A),
                                              ),
                                            )
                                          : ProductImageTile(
                                              url: line.images.first,
                                              fit: BoxFit.cover,
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          line.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF1F2A2E),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          [
                                            if (line.selectedShade != null &&
                                                line.selectedShade!.isNotEmpty)
                                              line.selectedShade!,
                                            if (line.selectedSize != null &&
                                                line.selectedSize!.isNotEmpty)
                                              'Size ${line.selectedSize!}',
                                          ].join(' · '),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Color(0xFF5F6B70),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          showPrice
                                              ? Pricing.money(
                                                  line.lineTotal,
                                                  currencySymbol:
                                                      config.currencySymbol,
                                                )
                                              : 'Contact for Price',
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF1F2A2E),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      InkWell(
                                        onTap: () =>
                                            store.decrementCart(line.lineKey),
                                        borderRadius: BorderRadius.circular(20),
                                        child: Container(
                                          width: 30,
                                          height: 30,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Colors.white,
                                            border: Border.all(
                                              color: const Color(0xFF0B6E6A),
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.remove,
                                            size: 16,
                                            color: Color(0xFF08524F),
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        child: Text(
                                          '${line.quantity}',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF1F2A2E),
                                          ),
                                        ),
                                      ),
                                      InkWell(
                                        onTap: () =>
                                            store.incrementCart(line.lineKey),
                                        borderRadius: BorderRadius.circular(20),
                                        child: Container(
                                          width: 30,
                                          height: 30,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Colors.white,
                                            border: Border.all(
                                              color: const Color(0xFF0B6E6A),
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.add,
                                            size: 16,
                                            color: Color(0xFF08524F),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              // RIGHT COLUMN: Order Summary (Payment radios + Promo + Totals + Confirm order)
              SizedBox(
                width: 380,
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: cardBox(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Order summary',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1F2A2E),
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Payment method radios
                      RadioGroup<String>(
                        groupValue: _paymentMethod,
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _paymentMethod = value);
                          }
                        },
                        child: Column(
                          children: [
                            for (final method in _payments)
                              InkWell(
                                onTap: () => setState(
                                  () => _paymentMethod = method.name,
                                ),
                                borderRadius: BorderRadius.circular(10),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    children: [
                                      Radio<String>(
                                        value: method.name,
                                        activeColor: const Color(0xFF0B6E6A),
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          method.name,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight:
                                                _paymentMethod == method.name
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color:
                                                _paymentMethod == method.name
                                                ? const Color(0xFF1F2A2E)
                                                : const Color(0xFF7A8C8B),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Promo pill input + Apply pill button
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFAF9F6),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: const Color(0xFFE5E7E4)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _promoController,
                                onSubmitted: (_) => handleApplyPromo(),
                                decoration: const InputDecoration(
                                  hintText: 'Add Promo',
                                  hintStyle: TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF7A8C8B),
                                  ),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                ),
                              ),
                            ),
                            FilledButton(
                              onPressed: handleApplyPromo,
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF0A2E2C),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 22,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                              ),
                              child: const Text(
                                'Apply',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_promoError != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          _promoError!,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Colors.redAccent,
                          ),
                        ),
                      ] else if (store.appliedCoupon != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 14,
                              color: Color(0xFF0B6E6A),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Applied: ${store.appliedCoupon!.code}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF08524F),
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: store.removeCoupon,
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                              ),
                              child: const Text(
                                'Remove',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 18),
                      totalRow(
                        'Subtotal',
                        showPrice
                            ? Pricing.money(
                                totals.subtotal,
                                currencySymbol: config.currencySymbol,
                              )
                            : 'Contact',
                      ),
                      totalRow(
                        'Delivery fee',
                        showPrice
                            ? (totals.shipping > 0
                                  ? Pricing.money(
                                      totals.shipping,
                                      currencySymbol: config.currencySymbol,
                                    )
                                  : 'Free')
                            : 'Contact',
                      ),
                      if (totals.discount > 0)
                        totalRow(
                          'Coupon discount',
                          '-${Pricing.money(totals.discount, currencySymbol: config.currencySymbol)}',
                          valueColor: const Color(0xFF0B6E6A),
                        ),
                      totalRow(
                        'Taxes',
                        showPrice
                            ? Pricing.money(
                                totals.tax,
                                currencySymbol: config.currencySymbol,
                              )
                            : 'Contact',
                      ),
                      const Divider(height: 20, color: Color(0xFFE5E7E4)),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1F2A2E),
                            ),
                          ),
                          Text(
                            showPrice
                                ? Pricing.money(
                                    totals.grandTotal,
                                    currencySymbol: config.currencySymbol,
                                  )
                                : 'Contact',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1F2A2E),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 48,
                        child: FilledButton(
                          onPressed: !canPlaceOrder
                              ? null
                              : () {
                                  if (_selectedAddress < 0 ||
                                      _selectedAddress >= _addresses.length) {
                                    setState(() {
                                      _editingDelivery = true;
                                      _addingAddress = true;
                                    });
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Add or select a delivery address first.',
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                  _placeOrder(config, store, user);
                                },
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF0B6E6A),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(28),
                            ),
                          ),
                          child: Text(
                            _placingOrder
                                ? 'Placing order...'
                                : 'Confirm order',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            size: 13,
                            color: Color(0xFF08524F),
                          ),
                          SizedBox(width: 5),
                          Text(
                            '100% BIS Hallmarked · Insured Vault Transit',
                            style: TextStyle(
                              color: Color(0xFF5F6B70),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryBody(
    BuildContext context,
    BusinessConfig config,
    CommerceStore store,
  ) {
    final showPrice = config.rules.showPrices;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final line in store.cart)
          _LineSummary(
            image: line.images.isEmpty ? null : line.images.first,
            name: line.name,
            qty: line.quantity,
            amount: line.lineTotal,
            showPrice: showPrice,
            currency: config.currencySymbol,
          ),
        const SizedBox(height: AppSpacing.sm),
        const Divider(height: 1),
        const SizedBox(height: AppSpacing.sm),
        OrderSummary(
          totals: store.cartTotals,
          showPrice: showPrice,
          currency: config.currencySymbol,
          primary: config.primaryColor,
        ),
      ],
    );
  }

  Widget _bottomBar(
    BuildContext context,
    BusinessConfig config,
    CommerceStore store,
    AppUser? user,
  ) {
    final showPrice = config.rules.showPrices;
    final label = _placingOrder
        ? 'Placing order...'
        : _step == _titles.length - 1
        ? (showPrice
              ? 'Place order · ${Pricing.money(store.cartTotals.grandTotal, currencySymbol: config.currencySymbol)}'
              : 'Place order')
        : 'Continue';

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (_step > 0) ...[
              SizedBox(
                width: 110,
                child: AppButton(
                  text: 'Back',
                  type: AppButtonType.outlined,
                  onPressed: () => setState(() => _step -= 1),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
            ],
            Expanded(
              child: AppButton(
                text: label,
                isLoading: _placingOrder,
                onPressed:
                    _placingOrder ||
                        (_step == _titles.length - 1 &&
                            store.cartHasUnavailableItems)
                    ? null
                    : () => _advance(context, config, store, user),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _accordionStep(
    BuildContext context,
    BusinessConfig config,
    CommerceStore store,
    AppUser? user,
    int index,
  ) {
    final done = index < _step;
    final current = index == _step;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        onTap: done ? () => setState(() => _step = index) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done || current
                        ? config.primaryColor
                        : Theme.of(context).dividerColor,
                  ),
                  child: done
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : Text(
                          '${index + 1}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: done || current
                                ? Colors.white
                                : AppPalette.textSecondary,
                          ),
                        ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _titles[index],
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      if (done && _doneSummary(index, store) != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            _doneSummary(index, store)!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppPalette.textSecondary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (done)
                  Text(
                    'Edit',
                    style: AppTypography.caption.copyWith(
                      fontWeight: FontWeight.w600,
                      color: config.primaryColor,
                    ),
                  ),
              ],
            ),
            if (current) ...[
              const SizedBox(height: AppSpacing.md),
              _stepBody(context, config, store, index),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  if (index > 0) ...[
                    AppButton(
                      text: 'Back',
                      type: AppButtonType.outlined,
                      onPressed: () => setState(() => _step -= 1),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  const Spacer(),
                  AppButton(
                    text: _placingOrder
                        ? 'Placing order...'
                        : index == _titles.length - 1
                        ? (config.rules.showPrices
                              ? 'Place order · ${Pricing.money(store.cartTotals.grandTotal, currencySymbol: config.currencySymbol)}'
                              : 'Place order')
                        : 'Continue',
                    isLoading: _placingOrder && index == _titles.length - 1,
                    onPressed:
                        _placingOrder ||
                            (index == _titles.length - 1 &&
                                store.cartHasUnavailableItems)
                        ? null
                        : () => _advance(context, config, store, user),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------- steps

  Widget _stepBody(
    BuildContext context,
    BusinessConfig config,
    CommerceStore store,
    int step,
  ) {
    return switch (step) {
      0 => _addressStep(context, config),
      1 => _deliveryStep(context, config),
      2 => _paymentStep(context, config),
      _ => _reviewStep(context, config, store),
    };
  }

  Widget _sectionHeader(
    BuildContext context,
    String title, {
    required EdgeInsetsGeometry padding,
  }) {
    return Padding(
      padding: padding,
      child: Text(
        title,
        style: AppTypography.sectionTitle.copyWith(
          fontSize: Responsive.fontSize(
            context,
            mobile: 14,
            tablet: 15,
            desktop: 16,
          ),
        ),
      ),
    );
  }

  Widget _addressStep(BuildContext context, BusinessConfig config) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          context,
          'Delivery address',
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        ),
        if (_loadingAddresses)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_addresses.isNotEmpty)
          RadioGroup<int>(
            groupValue: _selectedAddress,
            onChanged: (value) =>
                setState(() => _selectedAddress = value ?? -1),
            child: Column(
              children: [
                for (var i = 0; i < _addresses.length; i++)
                  _AddressCard(
                    label: _addresses[i].label,
                    address: _addresses[i].formattedAddress,
                    selected: i == _selectedAddress,
                    accent: config.primaryColor,
                    value: i,
                  ),
              ],
            ),
          )
        else
          AppCard(
            child: Row(
              children: [
                const Icon(Icons.location_on_outlined),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    _addressLoadError ??
                        'No saved delivery address. Add a verified address to continue.',
                    style: TextStyle(color: AppPalette.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        if (_addressLoadError != null && _addresses.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              'Saved addresses could not be refreshed: $_addressLoadError',
              style: const TextStyle(color: Colors.red, fontSize: 12),
            ),
          ),
        if (!_addingAddress) ...[
          const SizedBox(height: AppSpacing.xs),
          AppButton(
            text: 'Add new address',
            type: AppButtonType.outlined,
            icon: Icons.add,
            isExpanded: true,
            onPressed: () => setState(() {
              _addingAddress = true;
              _errors = const {};
            }),
          ),
        ],
        if (_addingAddress) ...[
          const SizedBox(height: AppSpacing.sm),
          _addressForm(context, config),
        ],
      ],
    );
  }

  Future<void> _loadAddresses() async {
    setState(() {
      _loadingAddresses = true;
      _addressLoadError = null;
    });
    try {
      final addresses = await _addressService.list();
      if (!mounted) return;
      setState(() {
        _addresses
          ..clear()
          ..addAll(addresses);
        _selectedAddress = _addresses.indexWhere(
          (address) => address.isDefault,
        );
        if (_selectedAddress == -1 && _addresses.isNotEmpty) {
          _selectedAddress = 0;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _addressLoadError = error.toString());
    } finally {
      if (mounted) setState(() => _loadingAddresses = false);
    }
  }

  Widget _addressForm(BuildContext context, BusinessConfig config) {
    InputDecoration decoration(String hint, String? error) => InputDecoration(
      hintText: hint,
      errorText: error,
      isDense: true,
      border: const OutlineInputBorder(),
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'New address',
            style: AppTypography.subtitle.copyWith(fontSize: 14),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _name,
            decoration: decoration('Full name', _errors['name']),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: decoration('Phone (10 digits)', _errors['phone']),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _pincode,
            keyboardType: TextInputType.number,
            decoration: decoration('Pincode (6 digits)', _errors['pincode']),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _address,
            maxLines: 1,
            minLines: 1,
            decoration: decoration(
              'House / building / street',
              _errors['address'],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _addressLine2,
            decoration: decoration('Area / locality (optional)', null),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _landmark,
            decoration: decoration('Landmark (optional)', null),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _city,
            decoration: decoration('City', _errors['city']),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _state,
            decoration: decoration('State / Union Territory', _errors['state']),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _stateCode,
            textCapitalization: TextCapitalization.characters,
            maxLength: 2,
            decoration: decoration(
              'GST state code (2 characters)',
              _errors['stateCode'],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _gst,
            decoration: decoration('GST number (optional)', null),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Save as',
            style: AppTypography.caption.copyWith(
              color: AppPalette.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              ChoiceChip(
                label: const Text('Home'),
                selected: _addressType == 'Home',
                onSelected: (_) => setState(() => _addressType = 'Home'),
              ),
              const SizedBox(width: AppSpacing.sm),
              ChoiceChip(
                label: const Text('Work'),
                selected: _addressType == 'Work',
                onSelected: (_) => setState(() => _addressType = 'Work'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  text: 'Cancel',
                  type: AppButtonType.outlined,
                  onPressed: () => setState(() {
                    _addingAddress = false;
                    _errors = const {};
                  }),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppButton(
                  text: 'Save address',
                  isLoading: _savingAddress,
                  onPressed: _savingAddress ? null : _saveAddress,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _saveAddress() async {
    final errors = <String, String>{};
    if (_name.text.trim().isEmpty) errors['name'] = 'Enter your name';
    if (!RegExp(
      r'^\+?\d{8,15}$',
    ).hasMatch(_phone.text.trim().replaceAll(' ', ''))) {
      errors['phone'] = 'Enter a valid phone number';
    }
    if (!RegExp(r'^\d{6}$').hasMatch(_pincode.text.trim())) {
      errors['pincode'] = 'Enter a 6-digit pincode';
    }
    if (_address.text.trim().isEmpty) errors['address'] = 'Enter your address';
    if (_city.text.trim().isEmpty) errors['city'] = 'Enter your city';
    if (_state.text.trim().isEmpty) errors['state'] = 'Enter your state';
    if (!RegExp(r'^[A-Za-z0-9]{2}$').hasMatch(_stateCode.text.trim())) {
      errors['stateCode'] = 'Enter a 2-character state code';
    }

    setState(() => _errors = errors);
    if (errors.isNotEmpty) return;

    setState(() => _savingAddress = true);
    try {
      final phone = _phone.text.trim().replaceAll(' ', '');
      final token = await BackendSessionService.ensureSession(
        role: UserRole.customer,
        name: _name.text.trim(),
        phone: phone.startsWith('+') ? phone : '+91$phone',
      );
      if (token == null || token.isEmpty) {
        throw StateError('Sign in before saving a delivery address.');
      }
      final saved = await _addressService.save(
        SavedAddress(
          id: '',
          label: _addressType,
          name: _name.text.trim(),
          phone: phone.startsWith('+') ? phone : '+91$phone',
          flat: _address.text.trim(),
          area: [
            _addressLine2.text.trim(),
            _landmark.text.trim(),
          ].where((part) => part.isNotEmpty).join(', '),
          city: _city.text.trim(),
          state: _state.text.trim(),
          stateCode: _stateCode.text.trim().toUpperCase(),
          pincode: _pincode.text.trim(),
          gstIn: _gst.text.trim().isEmpty ? null : _gst.text.trim(),
          isDefault: _addresses.isEmpty,
        ),
      );
      if (!mounted) return;
      setState(() {
        final index = _addresses.indexWhere(
          (address) => address.id == saved.id,
        );
        if (index == -1) {
          _addresses.add(saved);
          _selectedAddress = _addresses.length - 1;
        } else {
          _addresses[index] = saved;
          _selectedAddress = index;
        }
        _addingAddress = false;
        _errors = const {};
        _addressLoadError = null;
      });
      for (final controller in [
        _name,
        _phone,
        _pincode,
        _address,
        _addressLine2,
        _landmark,
        _city,
        _state,
        _stateCode,
        _gst,
      ]) {
        controller.clear();
      }
      _addressType = 'Home';
    } catch (error) {
      UiMessages.report('save address', error);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(UiMessages.saveFailed('Address'))));
    } finally {
      if (mounted) setState(() => _savingAddress = false);
    }
  }

  Widget _deliveryStep(BuildContext context, BusinessConfig config) {
    final erp = context.watch<ErpStore>();
    final activeOptions = erp.deliveryOptions.where((o) => o.isActive).toList();
    final displayOptions = activeOptions.isNotEmpty ? activeOptions : _fallbackDeliveries();

    // Clamp selection to valid range
    if (_deliveryOption >= displayOptions.length) {
      _deliveryOption = 0;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          context,
          'Delivery option',
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        ),
        if (activeOptions.isEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.amber.shade200),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: Colors.amber.shade700, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Using default delivery options. Configure custom options in Owner → Delivery Options.',
                    style: TextStyle(color: Colors.amber.shade800, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        RadioGroup<int>(
          groupValue: _deliveryOption,
          onChanged: (value) => setState(() => _deliveryOption = value ?? 0),
          child: Column(
            children: [
              for (var i = 0; i < displayOptions.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: AppCard(
                    child: RadioListTile<int>(
                      value: i,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      activeColor: config.primaryColor,
                      title: Row(
                        children: [
                          Icon(_getIconData(displayOptions[i].iconName), size: 19, color: config.primaryColor),
                          const SizedBox(width: AppSpacing.sm),
                          Flexible(
                            child: Text(
                              displayOptions[i].name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                      subtitle: Text(
                        '${displayOptions[i].description} · ${displayOptions[i].etaLabel} · ${displayOptions[i].feeLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppPalette.textSecondary,
                        ),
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

  List<DeliveryOptionModel> _fallbackDeliveries() {
    return [
      DeliveryOptionModel(
        id: 'fallback-standard',
        name: 'Standard Delivery',
        description: 'Insured vault courier',
        daysMin: 3,
        daysMax: 5,
        baseFee: 100,
        freeShippingThreshold: 5000,
        iconName: 'local_shipping',
      ),
      DeliveryOptionModel(
        id: 'fallback-express',
        name: 'Express Delivery',
        description: 'Insured air vault transit',
        daysMin: 2,
        daysMax: 2,
        baseFee: 250,
        freeShippingThreshold: 10000,
        iconName: 'airport_shuttle',
      ),
      DeliveryOptionModel(
        id: 'fallback-priority',
        name: 'Priority Delivery',
        description: 'Dedicated armoured hand-carry',
        daysMin: 1,
        daysMax: 1,
        baseFee: 500,
        freeShippingThreshold: 20000,
        iconName: 'delivery_dining',
      ),
    ];
  }

  IconData _getIconData(String name) {
    switch (name) {
      case 'local_shipping': return Icons.local_shipping;
      case 'delivery_dining': return Icons.delivery_dining;
      case 'airport_shuttle': return Icons.airport_shuttle;
      case 'two_wheeler': return Icons.two_wheeler;
      case 'pedal_bike': return Icons.pedal_bike;
      case 'electric_bike': return Icons.electric_bike;
      case 'local_shipping_outlined': return Icons.local_shipping_outlined;
      case 'delivery_dining_outlined': return Icons.delivery_dining_outlined;
      default: return Icons.local_shipping;
    }
  }

  Widget _paymentStep(BuildContext context, BusinessConfig config) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          context,
          'Payment method',
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        ),
        RadioGroup<String>(
          groupValue: _paymentMethod,
          onChanged: (value) => setState(() => _paymentMethod = value ?? 'UPI'),
          child: Column(
            children: [
              for (final option in _payments)
                _PaymentCard(
                  name: option.name,
                  icon: option.icon,
                  note: option.note,
                  selected: option.name == _paymentMethod,
                  accent: config.primaryColor,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _reviewStep(
    BuildContext context,
    BusinessConfig config,
    CommerceStore store,
  ) {
    final showPrice = config.rules.showPrices;
    final address =
        _selectedAddress >= 0 && _selectedAddress < _addresses.length
        ? _addresses[_selectedAddress]
        : null;
    final erp = context.read<ErpStore>();
    final activeOptions = erp.deliveryOptions.where((o) => o.isActive).toList();
    final displayOptions = activeOptions.isNotEmpty ? activeOptions : _fallbackDeliveries();
    final delivery = _deliveryOption < displayOptions.length ? displayOptions[_deliveryOption] : displayOptions.first;
    final payment = _payments.firstWhere(
      (option) => option.name == _paymentMethod,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_orderErrorMessage != null) ...[
          _OrderErrorNotice(message: _orderErrorMessage!),
          const SizedBox(height: AppSpacing.md),
        ],
        if (store.cartHasUnavailableItems) ...[
          AppCard(
            child: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.red),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Stock changed while you were shopping. Remove or adjust unavailable quantities before placing this order.',
                    style: TextStyle(color: Colors.red.shade800),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        _sectionHeader(
          context,
          'Items',
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in store.cart)
                _LineSummary(
                  image: line.images.isEmpty ? null : line.images.first,
                  name: line.name,
                  qty: line.quantity,
                  amount: line.lineTotal,
                  showPrice: showPrice,
                  currency: config.currencySymbol,
                ),
            ],
          ),
        ),
        _sectionHeader(
          context,
          'Ship to',
          padding: const EdgeInsets.only(
            top: AppSpacing.md,
            bottom: AppSpacing.sm,
          ),
        ),
        AppCard(
          child: address == null
              ? const Text('No saved delivery address selected.')
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.location_on_outlined, size: 18),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            address.label,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            address.formattedAddress,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.35,
                              color: AppPalette.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${address.name} · ${address.phone}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppPalette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
        _sectionHeader(
          context,
          'Delivery',
          padding: const EdgeInsets.only(
            top: AppSpacing.md,
            bottom: AppSpacing.sm,
          ),
        ),
        AppCard(
          child: Row(
            children: [
              const Icon(Icons.local_shipping_outlined, size: 18),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      delivery.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${delivery.description} · ${delivery.etaLabel}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppPalette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        _sectionHeader(
          context,
          'Payment',
          padding: const EdgeInsets.only(
            top: AppSpacing.md,
            bottom: AppSpacing.sm,
          ),
        ),
        AppCard(
          child: Row(
            children: [
              Icon(payment.icon, size: 18),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      payment.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      payment.note,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppPalette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: OrderSummary(
            totals: store.cartTotals,
            showPrice: showPrice,
            currency: config.currencySymbol,
            primary: config.primaryColor,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
    );
  }

  // ------------------------------------------------------------ flow

  void _advance(
    BuildContext context,
    BusinessConfig config,
    CommerceStore store,
    AppUser? user,
  ) {
    if (store.cartHasUnavailableItems) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Some items are now out of stock. Update your cart before placing the order.',
          ),
        ),
      );
      return;
    }
    if (_step == 0 &&
        (_loadingAddresses ||
            _selectedAddress < 0 ||
            _selectedAddress >= _addresses.length)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _loadingAddresses
                ? 'Wait while your saved addresses load.'
                : 'Add or select a saved delivery address before continuing.',
          ),
        ),
      );
      return;
    }
    if (_step < _titles.length - 1) {
      setState(() => _step += 1);
      return;
    }
    _placeOrder(config, store, user);
  }

  Future<void> _placeOrder(
    BusinessConfig config,
    CommerceStore store,
    AppUser? user,
  ) async {
    final cartItems = List.of(store.cart);
    if (cartItems.isEmpty || _placingOrder) return;
    if (_selectedAddress < 0 || _selectedAddress >= _addresses.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a saved delivery address first.')),
      );
      return;
    }

    final selectedAddress = _addresses[_selectedAddress];
    final customerName = selectedAddress.name;
    final client = AuthedClient();
    setState(() {
      _placingOrder = true;
      _orderStage = 0;
      _orderErrorMessage = null;
    });
    try {
      final token = await BackendSessionService.ensureSession(
        role: UserRole.customer,
        name: customerName,
        phone: selectedAddress.phone,
      );
      if (token == null || token.isEmpty) {
        throw StateError(
          'Sign in or enter a valid mobile number before placing your order.',
        );
      }
      if (mounted) setState(() => _orderStage = 1);

      final paymentMethod = switch (_paymentMethod) {
        'Credit/Debit Card' => 'CARD',
        'Net Banking' => 'NETBANKING',
        'Cash on Delivery' => 'COD',
        _ => 'UPI',
      };
      final erp = context.read<ErpStore>();
      final activeOptions = erp.deliveryOptions.where((o) => o.isActive).toList();
      final displayOptions = activeOptions.isNotEmpty ? activeOptions : _fallbackDeliveries();
      final selectedDelivery = _deliveryOption < displayOptions.length ? displayOptions[_deliveryOption] : displayOptions.first;
      final deliveryOption =
          selectedDelivery.name.toLowerCase().contains('priority')
          ? 'priority'
          : (selectedDelivery.name.toLowerCase().contains('express')
                ? 'express'
                : 'standard');
      final baseUri = Uri.parse(ApiConstants.baseUrl);
      final cartUri = baseUri.resolve('/api/v1/cart');
      final cartItemsUri = baseUri.resolve('/api/v1/cart/items');

      // The order service validates current catalogue price and reserves stock
      // atomically; mirror this device's cart into its server-side cart first.
      final clearResponse = await client
          .delete(cartUri)
          .timeout(const Duration(seconds: 15));
      if (clearResponse.statusCode != 204) {
        _reportCheckoutApiFailure(clearResponse.statusCode, 'Cart preparation');
        throw StateError(
          'Could not prepare your saved cart for checkout '
          '(${clearResponse.statusCode}).',
        );
      }
      for (final line in cartItems) {
        final cartResponse = await client
            .post(
              cartItemsUri,
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode({
                'productId': line.productId,
                'quantity': line.quantity,
                'size': line.selectedSize,
                'shade': line.selectedShade,
              }),
            )
            .timeout(const Duration(seconds: 15));
        if (cartResponse.statusCode != 200) {
          _reportCheckoutApiFailure(
            cartResponse.statusCode,
            'Cart item validation',
          );
          throw StateError(_serverError(cartResponse));
        }
      }

      if (mounted) setState(() => _orderStage = 2);
      final idempotencyKey = _pendingIdempotencyKey ??= _generateIdempotencyKey();
      final response = await client
          .post(
            baseUri.resolve('/api/v1/orders'),
            headers: {
              'Content-Type': 'application/json',
              'Idempotency-Key': idempotencyKey,
            },
            body: jsonEncode({
              'shippingAddressId': selectedAddress.id,
              'billingAddressId': selectedAddress.id,
              'paymentMethod': paymentMethod,
              'deliveryOption': deliveryOption,
              'buyerGstin': selectedAddress.gstIn,
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 201) {
        _reportCheckoutApiFailure(response.statusCode, 'Order submission');
        throw StateError(_serverError(response));
      }
      _pendingIdempotencyKey = null;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map ||
          decoded['orders'] is! List ||
          (decoded['orders'] as List).isEmpty) {
        throw const FormatException('The server did not return a saved order.');
      }
      final firstOrder = (decoded['orders'] as List).first;
      if (firstOrder is! Map || firstOrder['id'] == null) {
        throw const FormatException(
          'The server did not return a saved order ID.',
        );
      }

      final order = store.placeOrder(
        customerId: BackendSessionService.backendUserId ?? user?.id ?? 'guest',
        customerName: customerName,
        deliveryAddress: selectedAddress.formattedAddress,
        paymentMethod: _paymentMethod,
      );
      if (order == null) return;
      store.attachBackendOrderId(order.id, firstOrder['id'].toString());

      if (!mounted) return;
      GoRouter.maybeOf(context)?.go('/order-success/${order.id}');
    } catch (error) {
      if (!mounted) return;
      final message = _orderFailureMessage(error);
      debugPrint('[place order] $message');
      setState(() => _orderErrorMessage = message);
    } finally {
      client.close();
      if (mounted) setState(() => _placingOrder = false);
    }
  }

  String _serverError(http.Response response) {
    try {
      final body = jsonDecode(response.body);
      if (body is Map) {
        final errors = body['errors'];
        if (errors is Map) {
          final messages = errors.values
              .expand(
                (value) => value is List
                    ? value.map((message) => message.toString())
                    : [value.toString()],
              )
              .where((message) => message.trim().isNotEmpty)
              .toList();
          if (messages.isNotEmpty) return messages.join(' ');
        }
        return (body['detail'] ??
                body['title'] ??
                body['message'] ??
                'Order could not be placed (${response.statusCode}).')
            .toString();
      }
    } on FormatException {
      // Some reverse proxies return plain text for errors.
    }
    return 'Order could not be placed (${response.statusCode}).';
  }

  void _reportCheckoutApiFailure(int statusCode, String operation) {
    if (statusCode < 500) return;
    unawaited(
      AppIssueReporter.report(
        category: 'api_error',
        screen: 'Checkout',
        operation: operation,
        statusCode: statusCode,
      ),
    );
  }

  String _orderFailureMessage(Object error) {
    final rawDetail = switch (error) {
      StateError(:final message) => message.toString(),
      FormatException(:final message) => message,
      _ => null,
    };
    final detail = UiMessages.safeDetail(rawDetail);
    return detail == null
        ? "We couldn't confirm your order. Check your connection and try again."
        : 'Order not placed. $detail';
  }

  String? _doneSummary(int index, CommerceStore store) {
    final erp = context.read<ErpStore>();
    final activeOptions = erp.deliveryOptions.where((o) => o.isActive).toList();
    final displayOptions = activeOptions.isNotEmpty ? activeOptions : _fallbackDeliveries();
    final delivery = _deliveryOption < displayOptions.length ? displayOptions[_deliveryOption] : displayOptions.first;

    return switch (index) {
      0 =>
        _selectedAddress >= 0 && _selectedAddress < _addresses.length
            ? _addresses[_selectedAddress].formattedAddress
            : null,
      1 => delivery.name,
      2 => _paymentMethod,
      _ => null,
    };
  }

  String _etaLabel(int days) {
    final eta = DateTime.now().add(Duration(days: days));
    return 'Delivery by ${_weekdays[eta.weekday - 1]}, '
        '${eta.day} ${_months[eta.month - 1]}';
  }
}

class _OrderPlacementOverlay extends StatelessWidget {
  const _OrderPlacementOverlay({required this.stage});

  final int stage;

  static const _stageLabels = [
    'Verifying your checkout details',
    'Checking product availability',
    'Confirming your order',
  ];

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          const ModalBarrier(dismissible: false, color: Color(0x990A1615)),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 34,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x260A1615),
                          blurRadius: 32,
                          offset: Offset(0, 14),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 68,
                          height: 68,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 68,
                                height: 68,
                                child: CircularProgressIndicator(
                                  strokeWidth: 3.5,
                                  color: Color(0xFF0B6E6A),
                                  backgroundColor: Color(0xFFE8F6F5),
                                ),
                              ),
                              Icon(
                                Icons.lock_outline_rounded,
                                color: Color(0xFF1F2A2E),
                                size: 26,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        const Text(
                          'Securely placing your order..',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1F2A2E),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Please keep this window open while we verify availability and confirm your order.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF5F6B70),
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 22),
                        for (var index = 0; index < _stageLabels.length; index++)
                          Padding(
                            padding: EdgeInsets.only(
                              bottom: index == _stageLabels.length - 1 ? 0 : 10,
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: index < stage
                                      ? const Icon(
                                          Icons.check_circle_rounded,
                                          color: Color(0xFF0B6E6A),
                                          size: 19,
                                        )
                                      : index == stage
                                      ? const CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Color(0xFF0B6E6A),
                                        )
                                      : const Icon(
                                          Icons.circle_outlined,
                                          color: Color(0xFFB4C5C3),
                                          size: 18,
                                        ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _stageLabels[index],
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: index == stage
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: index <= stage
                                          ? const Color(0xFF1F2A2E)
                                          : const Color(0xFF7A8C8B),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderErrorNotice extends StatelessWidget {
  const _OrderErrorNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: error.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: error.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: error, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Order not placed',
                  style: TextStyle(color: error, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Your checkout details are still here. You can review them and try again.',
                  style: TextStyle(
                    color: AppPalette.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact progress stepper: four numbered stops with check marks behind the
/// shopper and a connector line to the next one.
class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.current});

  final int current;

  static const _labels = ['Address', 'Delivery', 'Payment', 'Review'];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          for (var i = 0; i < _labels.length; i++) ...[
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i <= current
                        ? AppPalette.goldDark
                        : AppPalette.surface,
                    border: i <= current
                        ? null
                        : Border.all(color: AppPalette.border),
                  ),
                  child: i < current
                      ? const Icon(Icons.check, size: 14, color: Colors.white)
                      : Text(
                          '${i + 1}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: i <= current
                                ? Colors.white
                                : AppPalette.textSecondary,
                          ),
                        ),
                ),
                const SizedBox(height: 4),
                Text(
                  _labels[i],
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: i == current
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: i <= current
                        ? AppPalette.textPrimary
                        : AppPalette.textMuted,
                  ),
                ),
              ],
            ),
            if (i < _labels.length - 1)
              Container(
                width: 20,
                height: 2,
                margin: const EdgeInsets.only(bottom: 16),
                color: i < current ? AppPalette.goldDark : AppPalette.divider,
              ),
          ],
        ],
      ),
    );
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({
    required this.label,
    required this.address,
    required this.selected,
    required this.accent,
    required this.value,
  });

  final String label;
  final String address;
  final bool selected;
  final Color accent;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        child: Row(
          children: [
            Radio<int>(value: value, activeColor: accent),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    address,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: Responsive.fontSize(context, mobile: 12.5),
                      color: selected ? null : AppPalette.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({
    required this.name,
    required this.icon,
    required this.note,
    required this.selected,
    required this.accent,
  });

  final String name;
  final IconData icon;
  final String note;
  final bool selected;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        child: RadioListTile<String>(
          value: name,
          dense: true,
          contentPadding: EdgeInsets.zero,
          activeColor: accent,
          title: Row(
            children: [
              Icon(icon, size: 19),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          subtitle: Text(
            note,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: AppPalette.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _LineSummary extends StatelessWidget {
  const _LineSummary({
    this.image,
    required this.name,
    required this.qty,
    required this.amount,
    required this.showPrice,
    required this.currency,
  });

  final String? image;
  final String name;
  final int qty;
  final int amount;
  final bool showPrice;
  final String currency;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              width: 48,
              height: 48,
              child: image == null || image!.isEmpty
                  ? const ColoredBox(
                      color: Color(0xFFF1F5F9),
                      child: Icon(
                        Icons.inventory_2_outlined,
                        color: Color(0xFF94A3B8),
                        size: 20,
                      ),
                    )
                  : ProductImageTile(
                      url: image!,
                      fit: BoxFit.cover,
                      placeholderIcon: Icons.inventory_2_outlined,
                      placeholderColor: const Color(0xFFF1F5F9),
                      placeholderAccent: const Color(0xFF94A3B8),
                    ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              '$name × $qty',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: Responsive.fontSize(context, mobile: 12.5),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            showPrice
                ? Pricing.money(amount, currencySymbol: currency)
                : 'Contact',
            style: TextStyle(
              fontSize: Responsive.fontSize(context, mobile: 12.5),
              fontWeight: FontWeight.w600,
              color: showPrice ? null : AppPalette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
