import 'package:flutter/material.dart';

import '../product.dart';
import 'order.dart';

/// A product sitting in the cart, with the variant the shopper chose.
@immutable
class CartItem {
  final String productId;
  final String name;
  final String brand;
  final int unitPrice;
  final int quantity;
  final List<String> images;
  final String? selectedSize;
  final String? selectedShade;

  // Jewellery Traceability & Kaarigar Information
  final String? kaarigarName;
  final String? kaarigarCode;
  final String? kaarigarPhone;
  final String? kaarigarWorkshop;
  final String? huid;
  final String? grossWeight;
  final String? netGoldWeight;
  final String? purity;

  const CartItem({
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
  });

  factory CartItem.fromProduct(
    Product product, {
    int quantity = 1,
    String? selectedSize,
    String? selectedShade,
  }) {
    return CartItem(
      productId: product.id,
      name: product.name,
      brand: product.brand,
      unitPrice: product.unitPriceForQuantity(quantity),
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
      netGoldWeight: product.specs['Net Gold Weight'] ?? product.specs['Net Weight'],
      purity: product.specs['Gold Purity'] ?? product.purity,
    );
  }

  int get lineTotal => unitPrice * quantity;

  /// Identity of a cart line. The same product in two sizes is two lines, so
  /// the variant is part of the key.
  String get lineKey =>
      '$productId|${selectedSize ?? '-'}|${selectedShade ?? '-'}';

  String get variantLabel {
    final parts = [
      if (selectedSize != null && selectedSize!.isNotEmpty) selectedSize!,
      if (selectedShade != null && selectedShade!.isNotEmpty) selectedShade!,
    ];
    return parts.join(' · ');
  }

  OrderItem toOrderItem() => OrderItem(
        productId: productId,
        name: name,
        brand: brand,
        unitPrice: unitPrice,
        quantity: quantity,
        images: images,
        selectedSize: selectedSize,
        selectedShade: selectedShade,
        kaarigarName: kaarigarName,
        kaarigarCode: kaarigarCode,
        kaarigarPhone: kaarigarPhone,
        kaarigarWorkshop: kaarigarWorkshop,
        huid: huid,
        grossWeight: grossWeight,
        netGoldWeight: netGoldWeight,
        purity: purity,
      );

  CartItem copyWith({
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
  }) =>
      CartItem(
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
      );

  Map<String, Object?> toJson() => {
        'productId': productId,
        'name': name,
        'brand': brand,
        'unitPrice': unitPrice,
        'quantity': quantity,
        'images': images,
        'selectedSize': selectedSize,
        'selectedShade': selectedShade,
      };

  factory CartItem.fromJson(Map<String, Object?> json) => CartItem(
        productId: json['productId'] as String? ?? '',
        name: json['name'] as String? ?? '',
        brand: json['brand'] as String? ?? '',
        unitPrice: (json['unitPrice'] as num?)?.toInt() ?? 0,
        quantity: (json['quantity'] as num?)?.toInt() ?? 1,
        images: (json['images'] as List?)?.cast<String>() ?? const [],
        selectedSize: json['selectedSize'] as String?,
        selectedShade: json['selectedShade'] as String?,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CartItem && other.lineKey == lineKey && other.quantity == quantity;

  @override
  int get hashCode => Object.hash(lineKey, quantity);
}
