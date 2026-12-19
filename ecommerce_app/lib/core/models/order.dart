import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../product.dart';

/// Lifecycle of an order, mirroring the marketplace convention: a customer
/// places it, the seller confirms, packs and ships, then it is delivered.
///
/// [next] and [canTransitionTo] make this a real state machine rather than a
/// free-text field, so a seller cannot jump an order straight to "Delivered"
/// and the customer's timeline is always derived, never hand-written.
enum OrderStatus {
  placed('Placed', 'We have your order', Icons.receipt_long_outlined),
  confirmed(
    'Confirmed',
    'Seller accepted your order',
    Icons.check_circle_outline,
  ),
  packed('Packed', 'Your items are being packed', Icons.inventory_2_outlined),
  shipped('Shipped', 'On the way to you', Icons.local_shipping_outlined),
  outForDelivery('Out for delivery', 'Arriving today', Icons.moving_outlined),
  delivered('Delivered', 'Delivered', Icons.done_all),
  cancelled('Cancelled', 'This order was cancelled', Icons.cancel_outlined),
  returned('Returned', 'This order was returned', Icons.undo);

  const OrderStatus(this.label, this.hint, this.icon);

  final String label;
  final String hint;
  final IconData icon;

  /// Statuses that mean the order is still moving forward.
  bool get isActive =>
      this != delivered && this != cancelled && this != returned;

  bool get isClosed => !isActive;

  /// The status a seller should advance to next, or null when closed.
  OrderStatus? get next {
    switch (this) {
      case OrderStatus.placed:
        return OrderStatus.confirmed;
      case OrderStatus.confirmed:
        return OrderStatus.packed;
      case OrderStatus.packed:
        return OrderStatus.shipped;
      case OrderStatus.shipped:
        return OrderStatus.outForDelivery;
      case OrderStatus.outForDelivery:
        return OrderStatus.delivered;
      case OrderStatus.delivered:
      case OrderStatus.cancelled:
      case OrderStatus.returned:
        return null;
    }
  }

  /// Sellers may only walk forward one step at a time, or cancel while the
  /// order is still active. Returns false for backwards or illegal jumps.
  bool canTransitionTo(OrderStatus target) {
    if (target == this) return false;
    if (isClosed) return false;
    return target == OrderStatus.cancelled || target == next;
  }

  Color get color {
    switch (this) {
      case OrderStatus.placed:
        return AppPalette.textSecondary;
      case OrderStatus.confirmed:
        return AppPalette.info;
      case OrderStatus.packed:
        return const Color(0xFF7C3AED);
      case OrderStatus.shipped:
        return AppPalette.info;
      case OrderStatus.outForDelivery:
        return AppPalette.warning;
      case OrderStatus.delivered:
        return AppPalette.success;
      case OrderStatus.cancelled:
        return AppPalette.error;
      case OrderStatus.returned:
        return AppPalette.error;
    }
  }

  /// Customer-facing timeline, derived from the current status so it can never
  /// disagree with the order's real state.
  static List<OrderStatus> get timeline => const [
    OrderStatus.placed,
    OrderStatus.confirmed,
    OrderStatus.packed,
    OrderStatus.shipped,
    OrderStatus.outForDelivery,
    OrderStatus.delivered,
  ];

  static OrderStatus fromName(String? name) {
    final normalized = (name ?? '').replaceAll('_', '').toLowerCase();
    for (final status in OrderStatus.values) {
      if (status.name.toLowerCase() == normalized) return status;
    }
    return OrderStatus.placed;
  }

  String get backendName => switch (this) {
    OrderStatus.placed => 'placed',
    OrderStatus.confirmed => 'confirmed',
    OrderStatus.packed => 'packed',
    OrderStatus.shipped => 'shipped',
    OrderStatus.outForDelivery => 'out_for_delivery',
    OrderStatus.delivered => 'delivered',
    OrderStatus.cancelled => 'cancelled',
    OrderStatus.returned => 'returned',
  };
}

/// One line on an order.
///
/// A snapshot of name/price/image is stored rather than a [Product] reference
/// so that later edits by the seller cannot rewrite the customer's history.
@immutable
class OrderItem {
  final String? backendId;
  final String productId;
  final String name;
  final String brand;
  final int unitPrice;
  final int quantity;
  final List<String> images;
  final String? selectedSize;
  final String? selectedShade;

  // Jewellery Artisan / Kaarigar & Manufacturing Traceability
  final String? kaarigarName;
  final String? kaarigarCode;
  final String? kaarigarPhone;
  final String? kaarigarWorkshop;
  final String? huid;
  final String? grossWeight;
  final String? netGoldWeight;
  final String? purity;
  final bool cancelled;
  final String? cancelReason;

  const OrderItem({
    this.backendId,
    required this.productId,
    required this.name,
    required this.brand,
    required this.unitPrice,
    required this.quantity,
    this.images = const [],
    this.selectedSize,
    this.selectedShade,
    this.kaarigarName,
    this.kaarigarCode,
    this.kaarigarPhone,
    this.kaarigarWorkshop,
    this.huid,
    this.grossWeight,
    this.netGoldWeight,
    this.purity,
    this.cancelled = false,
    this.cancelReason,
  });

  int get lineTotal => unitPrice * quantity;

  int get activeLineTotal => cancelled ? 0 : lineTotal;

  /// Size and shade the buyer picked, ready to print on a row.
  String get variantLabel {
    final parts = [
      if (selectedSize != null && selectedSize!.isNotEmpty) selectedSize!,
      if (selectedShade != null && selectedShade!.isNotEmpty) selectedShade!,
    ];
    return parts.join(' · ');
  }

  factory OrderItem.fromProduct(
    Product product, {
    int quantity = 1,
    String? selectedSize,
    String? selectedShade,
  }) {
    return OrderItem(
      productId: product.id,
      name: product.name,
      brand: product.brand,
      unitPrice: product.price,
      quantity: quantity,
      images: product.images,
      selectedSize: selectedSize,
      selectedShade: selectedShade,
      kaarigarName: product.specs['Kaarigar'],
      kaarigarCode: product.specs['Kaarigar Code'],
      kaarigarPhone: product.specs['Kaarigar Phone'],
      kaarigarWorkshop: product.specs['Kaarigar Workshop'],
      huid: product.specs['HUID'],
      grossWeight: product.specs['Gross Weight'],
      netGoldWeight:
          product.specs['Net Gold Weight'] ?? product.specs['Net Weight'],
      purity: product.specs['Gold Purity'] ?? product.purity,
    );
  }

  OrderItem copyWith({
    String? backendId,
    int? quantity,
    int? unitPrice,
    String? kaarigarName,
    String? kaarigarCode,
    String? kaarigarPhone,
    String? kaarigarWorkshop,
    String? huid,
    String? grossWeight,
    String? netGoldWeight,
    String? purity,
    bool? cancelled,
    String? cancelReason,
  }) => OrderItem(
    backendId: backendId ?? this.backendId,
    productId: productId,
    name: name,
    brand: brand,
    unitPrice: unitPrice ?? this.unitPrice,
    quantity: quantity ?? this.quantity,
    images: images,
    selectedSize: selectedSize,
    selectedShade: selectedShade,
    kaarigarName: kaarigarName ?? this.kaarigarName,
    kaarigarCode: kaarigarCode ?? this.kaarigarCode,
    kaarigarPhone: kaarigarPhone ?? this.kaarigarPhone,
    kaarigarWorkshop: kaarigarWorkshop ?? this.kaarigarWorkshop,
    huid: huid ?? this.huid,
    grossWeight: grossWeight ?? this.grossWeight,
    netGoldWeight: netGoldWeight ?? this.netGoldWeight,
    purity: purity ?? this.purity,
    cancelled: cancelled ?? this.cancelled,
    cancelReason: cancelReason ?? this.cancelReason,
  );

  Map<String, Object?> toJson() => {
    'backendId': backendId,
    'productId': productId,
    'name': name,
    'brand': brand,
    'unitPrice': unitPrice,
    'quantity': quantity,
    'images': images,
    'selectedSize': selectedSize,
    'selectedShade': selectedShade,
    'kaarigarName': kaarigarName,
    'kaarigarCode': kaarigarCode,
    'kaarigarPhone': kaarigarPhone,
    'kaarigarWorkshop': kaarigarWorkshop,
    'huid': huid,
    'grossWeight': grossWeight,
    'netGoldWeight': netGoldWeight,
    'purity': purity,
    'cancelled': cancelled,
    'cancelReason': cancelReason,
  };

  factory OrderItem.fromJson(Map<String, Object?> json) => OrderItem(
    backendId: json['backendId'] as String?,
    productId: json['productId'] as String? ?? '',
    name: json['name'] as String? ?? '',
    brand: json['brand'] as String? ?? '',
    unitPrice: (json['unitPrice'] as num?)?.toInt() ?? 0,
    quantity: (json['quantity'] as num?)?.toInt() ?? 1,
    images: (json['images'] as List?)?.cast<String>() ?? const [],
    selectedSize: json['selectedSize'] as String?,
    selectedShade: json['selectedShade'] as String?,
    kaarigarName: json['kaarigarName'] as String?,
    kaarigarCode: json['kaarigarCode'] as String?,
    kaarigarPhone: json['kaarigarPhone'] as String?,
    kaarigarWorkshop: json['kaarigarWorkshop'] as String?,
    huid: json['huid'] as String?,
    grossWeight: json['grossWeight'] as String?,
    netGoldWeight: json['netGoldWeight'] as String?,
    purity: json['purity'] as String?,
    cancelled: json['cancelled'] == true,
    cancelReason: json['cancelReason'] as String?,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OrderItem &&
          other.backendId == backendId &&
          other.productId == productId &&
          other.unitPrice == unitPrice &&
          other.quantity == quantity &&
          other.selectedSize == selectedSize &&
          other.selectedShade == selectedShade &&
          other.cancelled == cancelled &&
          other.cancelReason == cancelReason &&
          listEquals(other.images, images);

  @override
  int get hashCode => Object.hash(
    backendId,
    productId,
    unitPrice,
    quantity,
    selectedSize,
    selectedShade,
    cancelled,
    cancelReason,
    Object.hashAll(images),
  );
}

/// A customer order, visible to the buyer and to the seller who owns the items.
@immutable
class Order {
  final String id;

  /// Optional PostgreSQL UUID when persisted to the backend ordering module.
  final String? backendId;
  final String customerId;
  final String customerName;

  /// Owner whose shop fulfilled this order. Empty means platform stock.
  final String ownerId;
  final String ownerName;

  final List<OrderItem> items;
  final OrderStatus status;
  final DateTime placedAt;
  final DateTime? updatedAt;
  final String paymentMethod;
  final String paymentStatus;
  final String deliveryAddress;
  final int? backendTotal;

  /// Coupon redeemed on this order, if any — the seller console's redemption
  /// counts and the customer's order summary both read these (SPEC-18).
  final String? couponCode;
  final int couponDiscount;

  /// GST at 18%, the rate the rest of the app already assumes.
  static const double taxRate = 0.18;

  const Order({
    required this.id,
    this.backendId,
    required this.customerId,
    required this.customerName,
    required this.ownerId,
    required this.ownerName,
    required this.items,
    required this.placedAt,
    this.status = OrderStatus.placed,
    this.updatedAt,
    this.paymentMethod = 'UPI',
    this.paymentStatus = '',
    this.deliveryAddress = '',
    this.backendTotal,
    this.couponCode,
    this.couponDiscount = 0,
  });

  int get subtotal =>
      items.fold<int>(0, (sum, item) => sum + item.activeLineTotal);

  int get tax =>
      subtotal == 0 ? 0 : ((subtotal - couponDiscount) * taxRate).round();

  int get shipping => subtotal == 0 ? 0 : (subtotal >= 999 ? 0 : 79);

  int get total =>
      backendTotal ??
      (subtotal == 0 ? 0 : (subtotal - couponDiscount + tax + shipping));

  int get itemCount => items
      .where((item) => !item.cancelled)
      .fold<int>(0, (sum, item) => sum + item.quantity);

  int get cancelledItemCount => items
      .where((item) => item.cancelled)
      .fold<int>(0, (sum, item) => sum + item.quantity);

  bool get isFreeShipping => shipping == 0;

  /// Amount still needed to unlock free delivery, 0 once it is met.
  int get amountToFreeShipping {
    if (isFreeShipping) return 0;
    const threshold = 999;
    final gap = threshold - subtotal;
    return gap <= 0 ? 0 : gap;
  }

  Order copyWith({
    String? backendId,
    String? customerId,
    String? customerName,
    OrderStatus? status,
    DateTime? updatedAt,
    List<OrderItem>? items,
    String? deliveryAddress,
    String? paymentMethod,
    String? paymentStatus,
    int? backendTotal,
  }) {
    final nextStatus = status ?? this.status;
    // A status change is what the customer timeline reports, so stamp it here
    // rather than trusting every caller to remember.
    final stamped = nextStatus != this.status
        ? (updatedAt ?? DateTime.now())
        : (updatedAt ?? this.updatedAt);

    return Order(
      id: id,
      backendId: backendId ?? this.backendId,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      ownerId: ownerId,
      ownerName: ownerName,
      items: items ?? this.items,
      placedAt: placedAt,
      status: nextStatus,
      updatedAt: stamped,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      couponCode: couponCode,
      couponDiscount: couponDiscount,
      backendTotal: backendTotal ?? this.backendTotal,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Order &&
          other.id == id &&
          other.customerId == customerId &&
          other.ownerId == ownerId &&
          other.status == status &&
          other.paymentMethod == paymentMethod &&
          other.paymentStatus == paymentStatus &&
          other.backendTotal == backendTotal &&
          other.deliveryAddress == deliveryAddress &&
          listEquals(other.items, items);

  @override
  int get hashCode => Object.hash(
    id,
    customerId,
    ownerId,
    status,
    paymentMethod,
    paymentStatus,
    backendTotal,
    deliveryAddress,
    Object.hashAll(items),
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'backendId': backendId,
    'customerId': customerId,
    'customerName': customerName,
    'ownerId': ownerId,
    'ownerName': ownerName,
    'items': items.map((i) => i.toJson()).toList(),
    'status': status.name,
    'placedAt': placedAt.toIso8601String(),
    'updatedAt': updatedAt?.toIso8601String(),
    'paymentMethod': paymentMethod,
    'paymentStatus': paymentStatus,
    'deliveryAddress': deliveryAddress,
    'backendTotal': backendTotal,
    'couponCode': couponCode,
    'couponDiscount': couponDiscount,
  };

  factory Order.fromJson(Map<String, Object?> json) => Order(
    id: json['id'] as String? ?? '',
    backendId: json['backendId'] as String?,
    customerId: json['customerId'] as String? ?? '',
    customerName: json['customerName'] as String? ?? '',
    ownerId: json['ownerId'] as String? ?? '',
    ownerName: json['ownerName'] as String? ?? '',
    items: (json['items'] as List? ?? const [])
        .map((e) => OrderItem.fromJson((e as Map).cast<String, Object?>()))
        .toList(),
    status: OrderStatus.fromName(json['status'] as String?),
    placedAt:
        DateTime.tryParse(json['placedAt'] as String? ?? '') ?? DateTime.now(),
    updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
    paymentMethod: json['paymentMethod'] as String? ?? 'UPI',
    paymentStatus: json['paymentStatus'] as String? ?? '',
    deliveryAddress: json['deliveryAddress'] as String? ?? '',
    backendTotal: (json['backendTotal'] as num?)?.toInt(),
    couponCode: json['couponCode'] as String?,
    couponDiscount: (json['couponDiscount'] as num?)?.toInt() ?? 0,
  );

  /// Hydrates a live database order from `/api/v1/orders` or `/api/v1/owner/orders`.
  factory Order.fromBackendJson(
    Map<String, dynamic> json, {
    String fallbackCustomerId = 'guest',
    List<String> Function(String productId)? resolveImages,
  }) {
    final rawItems = (json['items'] as List? ?? const []);
    final totalMinor = (json['total'] as num?)?.toInt();
    final items = <OrderItem>[
      for (final raw in rawItems)
        if (raw is Map)
          () {
            final pid = (raw['productId'] ?? '').toString();
            final unitMinor = (raw['unitPrice'] as num?)?.toInt() ?? 0;
            final unitRupees = unitMinor >= 100 ? unitMinor ~/ 100 : unitMinor;
            return OrderItem(
              backendId: raw['id']?.toString(),
              productId: pid,
              name: (raw['name'] ?? 'Jewellery Piece').toString(),
              brand: (json['sellerName'] ?? 'Aurelle').toString(),
              unitPrice: unitRupees,
              quantity: (raw['quantity'] as num?)?.toInt() ?? 1,
              images: resolveImages?.call(pid) ?? const [],
              cancelled: raw['cancelled'] == true,
            );
          }(),
    ];

    final orderNum = (json['orderNumber'] ?? json['id'] ?? '').toString();
    final backendGuid = json['id']?.toString();
    return Order(
      id: orderNum,
      backendId: backendGuid,
      customerId: (json['customerId'] ?? fallbackCustomerId).toString(),
      customerName: (json['customerName'] ?? 'Verified Jewellery Buyer')
          .toString(),
      ownerId: (json['sellerId'] ?? '22222222-2222-4222-8222-222222222222')
          .toString(),
      ownerName: (json['sellerName'] ?? 'Aurelle Fine Jewellery').toString(),
      items: items,
      status: OrderStatus.fromName(json['status']?.toString()),
      placedAt:
          DateTime.tryParse(json['placedAt']?.toString() ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
      paymentMethod: (json['paymentMethod'] ?? 'UPI').toString(),
      paymentStatus: (json['paymentStatus'] ?? '').toString(),
      deliveryAddress: (json['deliveryAddress'] ?? '').toString(),
      backendTotal: totalMinor == null ? null : totalMinor ~/ 100,
    );
  }
}
