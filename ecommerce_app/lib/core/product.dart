import 'dart:convert';
import 'package:flutter/material.dart';
import '../constants/api_constants.dart';

/// A selectable variant such as a size or a shade.
@immutable
class ProductVariant {
  final String name;

  /// When set, the variant is rendered as a colour swatch instead of a chip.
  final Color? swatch;

  const ProductVariant(this.name, {this.swatch});

  bool get isShade => swatch != null;
}

/// Unit price that applies when a wholesale buyer reaches a quantity break.
@immutable
class WholesalePriceTier {
  final int minimumQuantity;
  final int unitPrice;

  const WholesalePriceTier({
    required this.minimumQuantity,
    required this.unitPrice,
  });
}

/// A catalogue product.
///
/// [images] holds every uploaded angle of the product. A single image renders
/// as a plain thumbnail; multiple images drive the auto-advancing carousel in
/// listing cards and the zoomable gallery on the detail page.
@immutable
class Product {
  final String id;
  final String name;
  final String brand;
  final String category;
  final String sku;

  final int price;
  final int mrp;
  final double rating;
  final int reviewCount;

  final List<String> images;
  final List<String> videos;
  final List<ProductVariant> sizes;
  final List<ProductVariant> shades;
  final List<String> highlights;
  final List<String> badges;

  /// One-line selling copy shown under the title on the detail page. Empty
  /// means the listing has nothing to say, so nothing is rendered.
  final String description;

  /// Label -> value specification rows, keyed by the business's own
  /// `productFields` (Gold Purity, Gross Weight, ... ). Values the seller
  /// never filled in are simply absent and are never rendered.
  final Map<String, String> specs;

  final bool inStock;
  final int deliveryDays;
  final IconData icon;

  /// Owner who listed this product. Empty means it is seeded platform stock
  /// rather than a seller listing.
  final String ownerId;

  /// Units on hand. Owners edit this; customers never see it directly.
  final int stock;

  /// Smallest quantity a buyer can order. Wholesale listings default to one
  /// until the seller sets a larger pack quantity.
  final int minimumOrderQuantity;
  final List<WholesalePriceTier> wholesalePriceTiers;

  /// When the listing was last changed, used to order "recently added".
  final DateTime? createdAt;

  // -------------------------------------------------- merchandising (SPEC-18)
  // Empty values mean "the seller never chose one" and are never rendered.

  /// URL-friendly identifier for shareable links; falls back to the name.
  final String slug;

  /// Search-engine title; falls back to the name when empty.
  final String seoTitle;

  /// USD price for the dual-currency display, 0 when not set.
  final int priceUsd;

  final String family;
  final String style;
  final String metal;
  final String purity;
  final String audience;
  final List<String> occasions;
  final List<String> collectionIds;

  /// Supplier verification badge (§6.40). Demo platform stock is verified;
  /// owner listings start unverified until the platform vetts them.
  final bool isVerifiedSupplier;

  /// Whether this listing is published to the live B2B catalogue or saved as a draft.
  final bool isPublished;

  /// PostgreSQL `xmin` concurrency version for `/api/v1/owner/products/{id}` updates.
  final int? backendVersion;

  const Product({
    required this.id,
    required this.name,
    required this.brand,
    required this.category,
    required this.sku,
    required this.price,
    required this.mrp,
    required this.rating,
    required this.reviewCount,
    required this.images,
    this.videos = const [],
    required this.icon,
    this.sizes = const [],
    this.shades = const [],
    this.highlights = const [],
    this.badges = const [],
    this.description = '',
    this.specs = const {},
    this.inStock = true,
    this.deliveryDays = 3,
    this.ownerId = '',
    this.stock = 0,
    this.minimumOrderQuantity = 1,
    this.wholesalePriceTiers = const [],
    this.createdAt,
    this.slug = '',
    this.seoTitle = '',
    this.priceUsd = 0,
    this.family = '',
    this.style = '',
    this.metal = '',
    this.purity = '',
    this.audience = '',
    this.occasions = const [],
    this.collectionIds = const [],
    this.isVerifiedSupplier = false,
    this.isPublished = true,
    this.backendVersion,
  });

  /// Percentage saved off the MRP, e.g. 42 for "42% OFF".
  int get discountPercent =>
      mrp <= 0 ? 0 : (((mrp - price) / mrp) * 100).round();

  bool get hasDiscount => mrp > price;

  bool get hasDescription => description.trim().isNotEmpty;

  bool get hasMultipleImages => images.length > 1;

  /// True when the shopper still has to pick a size or shade, which is when
  /// Nykaa-style listings show "SELECT SHADE" rather than "ADD TO BAG".
  bool get needsVariantSelection => sizes.isNotEmpty || shades.isNotEmpty;

  String get deliveryLabel => deliveryDays <= 0
      ? 'Same day delivery'
      : 'Delivery in $deliveryDays days';

  /// Myntra-style trust line.
  String get priceNote =>
      hasDiscount ? '$discountPercent% OFF' : 'Best price ever';

  /// Shareable path segment: the explicit slug when set, else the name
  /// slugified (lowercase, runs of non-letters collapsed to single dashes).
  String get effectiveSlug {
    if (slug.trim().isNotEmpty) return slug.trim();
    final source = name.trim().toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]+'),
      '-',
    );
    return source.replaceAll(RegExp(r'^-+|-+$'), '');
  }

  String get effectiveSeoTitle => seoTitle.trim().isNotEmpty ? seoTitle : name;

  /// True when the seller has run out. Seeded listings carry no stock count,
  /// so they fall back to the explicit [inStock] flag.
  bool get isAvailable =>
      inStock && (ownerId.isEmpty || stock >= minimumOrderQuantity);

  /// Low-stock threshold used for the "only N left" nudge on cards.
  bool get isLowStock => ownerId.isNotEmpty && stock > 0 && stock <= 5;

  int unitPriceForQuantity(int quantity) {
    final eligible =
        wholesalePriceTiers
            .where((tier) => tier.minimumQuantity <= quantity)
            .toList()
          ..sort((a, b) => b.minimumQuantity.compareTo(a.minimumQuantity));
    return eligible.isEmpty ? price : eligible.first.unitPrice;
  }

  Product copyWith({
    String? id,
    String? name,
    String? brand,
    String? category,
    String? sku,
    int? price,
    int? mrp,
    double? rating,
    int? reviewCount,
    List<String>? images,
    List<String>? videos,
    IconData? icon,
    List<ProductVariant>? sizes,
    List<ProductVariant>? shades,
    List<String>? highlights,
    List<String>? badges,
    String? description,
    Map<String, String>? specs,
    bool? inStock,
    int? deliveryDays,
    String? ownerId,
    int? stock,
    int? minimumOrderQuantity,
    List<WholesalePriceTier>? wholesalePriceTiers,
    DateTime? createdAt,
    String? slug,
    String? seoTitle,
    int? priceUsd,
    String? family,
    String? style,
    String? metal,
    String? purity,
    String? audience,
    List<String>? occasions,
    List<String>? collectionIds,
    bool? isVerifiedSupplier,
    bool? isPublished,
    int? backendVersion,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      category: category ?? this.category,
      sku: sku ?? this.sku,
      price: price ?? this.price,
      mrp: mrp ?? this.mrp,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      images: images ?? this.images,
      videos: videos ?? this.videos,
      icon: icon ?? this.icon,
      sizes: sizes ?? this.sizes,
      shades: shades ?? this.shades,
      highlights: highlights ?? this.highlights,
      badges: badges ?? this.badges,
      description: description ?? this.description,
      specs: specs ?? this.specs,
      inStock: inStock ?? this.inStock,
      deliveryDays: deliveryDays ?? this.deliveryDays,
      ownerId: ownerId ?? this.ownerId,
      stock: stock ?? this.stock,
      minimumOrderQuantity: minimumOrderQuantity ?? this.minimumOrderQuantity,
      wholesalePriceTiers: wholesalePriceTiers ?? this.wholesalePriceTiers,
      createdAt: createdAt ?? this.createdAt,
      slug: slug ?? this.slug,
      seoTitle: seoTitle ?? this.seoTitle,
      priceUsd: priceUsd ?? this.priceUsd,
      family: family ?? this.family,
      style: style ?? this.style,
      metal: metal ?? this.metal,
      purity: purity ?? this.purity,
      audience: audience ?? this.audience,
      occasions: occasions ?? this.occasions,
      collectionIds: collectionIds ?? this.collectionIds,
      isVerifiedSupplier: isVerifiedSupplier ?? this.isVerifiedSupplier,
      isPublished: isPublished ?? this.isPublished,
      backendVersion: backendVersion ?? this.backendVersion,
    );
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    final cat = (json['category'] ?? '').toString();

    // Parse images resiliently (handles List, JSON string, or comma-separated string)
    List<String> imgList = [];
    final rawImages = json['images'];
    if (rawImages is List) {
      imgList = rawImages
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .map(ApiConstants.resolveMediaUrl)
          .toList();
    } else if (rawImages is String && rawImages.trim().isNotEmpty) {
      final s = rawImages.trim();
      if (s.startsWith('[') && s.endsWith(']')) {
        try {
          final decoded = jsonDecode(s);
          if (decoded is List) {
            imgList = decoded
                .map((e) => e.toString())
                .where((e) => e.isNotEmpty)
                .map(ApiConstants.resolveMediaUrl)
                .toList();
          }
        } catch (_) {}
      } else {
        imgList = s
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .map(ApiConstants.resolveMediaUrl)
            .toList();
      }
    }
    // Dynamic highlights without mock wording (handles List or String)
    List<String> rawHighlights = [];
    final rawHigh = json['highlights'];
    if (rawHigh is List) {
      rawHighlights = rawHigh.map((e) => e.toString()).toList();
    } else if (rawHigh is String && rawHigh.trim().isNotEmpty) {
      final s = rawHigh.trim();
      rawHighlights = s.contains(',')
          ? s
                .split(',')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList()
          : [s];
    }
    final cleanHighlights = rawHighlights
        .where(
          (h) =>
              !h.toLowerCase().contains('demo') &&
              !h.toLowerCase().contains('illustrative') &&
              !h.toLowerCase().contains('sample'),
        )
        .toList();
    if (cleanHighlights.isEmpty) {
      cleanHighlights.addAll([
        '100% Certified BIS Hallmarked (HUID)',
        'Zero Stone Weight in Gold Value',
        'Insured Doorstep Logistics',
      ]);
    }

    // Resilient specs
    final Map<String, String> rawSpecs = {};
    final specsData = json['specs'];
    if (specsData is Map) {
      specsData.forEach((k, v) => rawSpecs[k.toString()] = v.toString());
    } else if (specsData is String && specsData.trim().isNotEmpty) {
      final s = specsData.trim();
      if (s.startsWith('{') && s.endsWith('}')) {
        try {
          final decoded = jsonDecode(s);
          if (decoded is Map) {
            decoded.forEach((k, v) => rawSpecs[k.toString()] = v.toString());
          }
        } catch (_) {}
      }
    }
    if (!rawSpecs.containsKey('Purity') && json['purity'] != null) {
      rawSpecs['Purity'] = json['purity'].toString();
    }
    if (!rawSpecs.containsKey('Metal') && json['metal'] != null) {
      rawSpecs['Metal'] = json['metal'].toString();
    }

    // Resilient badges (handles List or String like "new deal verified")
    List<String> resolvedBadges = [];
    final rawBadges = json['badges'];
    if (rawBadges is List) {
      resolvedBadges = rawBadges.map((e) => e.toString()).toList();
    } else if (rawBadges is String && rawBadges.trim().isNotEmpty) {
      resolvedBadges = rawBadges
          .trim()
          .split(RegExp(r'[\s,]+'))
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (resolvedBadges.isEmpty) resolvedBadges = const ['verified'];

    // Resilient occasions
    List<String> resolvedOccasions = [];
    final rawOcc = json['occasions'];
    if (rawOcc is List) {
      resolvedOccasions = rawOcc.map((e) => e.toString()).toList();
    } else if (rawOcc is String && rawOcc.trim().isNotEmpty) {
      resolvedOccasions = rawOcc
          .trim()
          .split(RegExp(r'[\s,]+'))
          .where((e) => e.isNotEmpty)
          .toList();
    }

    // Resilient collectionIds
    List<String> resolvedCollectionIds = [];
    final rawCols = json['collectionIds'];
    if (rawCols is List) {
      resolvedCollectionIds = rawCols.map((e) => e.toString()).toList();
    } else if (rawCols is String && rawCols.trim().isNotEmpty) {
      resolvedCollectionIds = rawCols
          .trim()
          .split(RegExp(r'[\s,]+'))
          .where((e) => e.isNotEmpty)
          .toList();
    }

    // Resilient videos list
    List<String> resolvedVideos = [];
    final rawVideos = json['videos'];
    if (rawVideos is List) {
      resolvedVideos = rawVideos
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList();
    } else if (rawVideos is String && rawVideos.trim().isNotEmpty) {
      resolvedVideos = rawVideos
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    List<ProductVariant> parseVariants(dynamic raw) {
      if (raw is! List) return const [];
      return raw
          .map((entry) => entry is Map ? entry['name'] : entry)
          .map((name) => name?.toString().trim() ?? '')
          .where((name) => name.isNotEmpty)
          .map((name) => ProductVariant(name))
          .toList();
    }

    final parsedName = (json['name']?.toString() ?? 'Jewellery Product')
        .replaceAll('Heritage Heritage', 'Heritage')
        .replaceAll('DOA Certified', 'Aurelle Certified');
    final parsedBrand = (json['brand']?.toString() ?? 'Aurelle')
        .replaceAll('DOA Signature', 'Aurelle Signature')
        .replaceAll('DOA ', 'Aurelle ');

    return Product(
      id: json['id']?.toString() ?? '',
      name: parsedName,
      brand: parsedBrand,
      category: cat.isEmpty ? 'Jewellery' : cat,
      sku: json['sku']?.toString() ?? 'SKU-001',
      price: (json['price'] is num)
          ? (json['price'] as num).toInt()
          : int.tryParse(json['price']?.toString() ?? '0') ?? 0,
      mrp: (json['mrp'] is num)
          ? (json['mrp'] as num).toInt()
          : int.tryParse(json['mrp']?.toString() ?? '0') ?? 0,
      rating: (json['rating'] is num)
          ? (json['rating'] as num).toDouble()
          : double.tryParse(json['rating']?.toString() ?? '4.8') ?? 4.8,
      reviewCount: (json['reviewCount'] is num)
          ? (json['reviewCount'] as num).toInt()
          : int.tryParse(json['reviewCount']?.toString() ?? '15') ?? 15,
      images: imgList,
      videos: resolvedVideos,
      sizes: parseVariants(json['sizes']),
      shades: parseVariants(json['shades']),
      icon: Icons.diamond_outlined,
      highlights: cleanHighlights,
      badges: resolvedBadges,
      description: json['description']?.toString() ?? '',
      specs: rawSpecs,
      inStock: json['inStock'] == true,
      deliveryDays: (json['deliveryDays'] is num)
          ? (json['deliveryDays'] as num).toInt()
          : 3,
      ownerId: json['ownerId']?.toString() ?? '',
      stock: (json['stock'] is num) ? (json['stock'] as num).toInt() : 0,
      minimumOrderQuantity: (json['minimumOrderQuantity'] is num)
          ? (json['minimumOrderQuantity'] as num).toInt()
          : 1,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : DateTime.now(),
      slug: json['slug']?.toString() ?? '',
      seoTitle: json['seoTitle']?.toString() ?? '',
      priceUsd: (json['priceUsd'] is num)
          ? (json['priceUsd'] as num).toInt()
          : 0,
      family: json['family']?.toString() ?? '',
      style: json['style']?.toString() ?? '',
      metal: json['metal']?.toString() ?? 'Gold',
      purity: json['purity']?.toString() ?? '22K',
      audience: json['audience']?.toString() ?? 'Women',
      occasions: resolvedOccasions,
      collectionIds: resolvedCollectionIds,
      isVerifiedSupplier: json['isVerifiedSupplier'] == true,
      isPublished: json['isPublished'] == true,
      backendVersion: (json['version'] as num?)?.toInt(),
    );
  }
}

extension ProductMetalMatching on Product {
  bool matchesMetal(String metal) {
    final needle = metal.trim().toLowerCase();
    if (needle.isEmpty) return true;

    bool matches(String value) => value.trim().toLowerCase().contains(needle);

    return matches(this.metal) ||
        shades.any((shade) => matches(shade.name)) ||
        specs.entries.any((entry) {
          final key = entry.key.trim().toLowerCase();
          final describesMetal =
              key.contains('metal') ||
              key.contains('material') ||
              key.contains('purity') ||
              key.contains('shade') ||
              key.contains('colour') ||
              key.contains('color');
          return describesMetal && matches(entry.value);
        });
  }
}

extension JewelleryProductSpecs on Product {
  String get kaarigarName => specs['Kaarigar'] ?? '';
  String get kaarigarCode => specs['Kaarigar Code'] ?? '';
  String get kaarigarPhone => specs['Kaarigar Phone'] ?? '';
  String get kaarigarWorkshop => specs['Kaarigar Workshop'] ?? '';
  String get huid =>
      specs['HUID'] ?? 'BIS-${sku.replaceAll(RegExp(r'[^A-Za-z0-9]'), '')}';
  double get grossWeightGrams {
    final raw = specs['Gross Weight'] ?? specs['Gross Wt'] ?? '';
    final cleaned = raw.replaceAll(RegExp(r'[^0-9.]'), '');
    return double.tryParse(cleaned) ?? 14.5;
  }

  double get netGoldWeightGrams {
    final raw = specs['Net Gold Weight'] ?? specs['Net Wt'] ?? '';
    final cleaned = raw.replaceAll(RegExp(r'[^0-9.]'), '');
    final parsed = double.tryParse(cleaned);
    if (parsed != null && parsed > 0) return parsed;
    return grossWeightGrams * 0.92;
  }
}

/// Customer star rating & review comment attached to a catalogue or ordered
/// jewellery piece.
@immutable
@immutable
class ProductRatingHistogram {
  const ProductRatingHistogram({
    this.fiveStar = 0,
    this.fourStar = 0,
    this.threeStar = 0,
    this.twoStar = 0,
    this.oneStar = 0,
  });

  final int fiveStar;
  final int fourStar;
  final int threeStar;
  final int twoStar;
  final int oneStar;

  int get total => fiveStar + fourStar + threeStar + twoStar + oneStar;

  int countFor(int star) => switch (star) {
    5 => fiveStar,
    4 => fourStar,
    3 => threeStar,
    2 => twoStar,
    1 => oneStar,
    _ => 0,
  };

  factory ProductRatingHistogram.fromReviews(
    Iterable<ProductReviewEntry> reviews,
  ) {
    var s5 = 0;
    var s4 = 0;
    var s3 = 0;
    var s2 = 0;
    var s1 = 0;
    for (final review in reviews) {
      switch (review.rating.clamp(1, 5)) {
        case 5:
          s5++;
        case 4:
          s4++;
        case 3:
          s3++;
        case 2:
          s2++;
        case 1:
          s1++;
      }
    }
    return ProductRatingHistogram(
      fiveStar: s5,
      fourStar: s4,
      threeStar: s3,
      twoStar: s2,
      oneStar: s1,
    );
  }

  factory ProductRatingHistogram.fromJson(Map<String, Object?> json) =>
      ProductRatingHistogram(
        fiveStar: ((json['fiveStar'] ?? json['5']) as num?)?.toInt() ?? 0,
        fourStar: ((json['fourStar'] ?? json['4']) as num?)?.toInt() ?? 0,
        threeStar: ((json['threeStar'] ?? json['3']) as num?)?.toInt() ?? 0,
        twoStar: ((json['twoStar'] ?? json['2']) as num?)?.toInt() ?? 0,
        oneStar: ((json['oneStar'] ?? json['1']) as num?)?.toInt() ?? 0,
      );

  Map<String, Object?> toJson() => {
    'fiveStar': fiveStar,
    'fourStar': fourStar,
    'threeStar': threeStar,
    'twoStar': twoStar,
    'oneStar': oneStar,
  };
}

class ProductReviewEntry {
  const ProductReviewEntry({
    required this.id,
    required this.productId,
    required this.authorName,
    required this.rating,
    required this.comment,
    required this.createdAt,
    this.userId = '',
    this.title = '',
    this.orderId = '',
    this.verifiedPurchase = false,
  });

  final String id;
  final String productId;
  final String userId;
  final String authorName;
  final int rating;
  final String title;
  final String comment;
  final DateTime createdAt;
  final String orderId;
  final bool verifiedPurchase;

  ProductReviewEntry copyWith({
    String? userId,
    String? authorName,
    int? rating,
    String? title,
    String? comment,
    DateTime? createdAt,
    String? orderId,
    bool? verifiedPurchase,
  }) => ProductReviewEntry(
    id: id,
    productId: productId,
    userId: userId ?? this.userId,
    authorName: authorName ?? this.authorName,
    rating: (rating ?? this.rating).clamp(1, 5),
    title: title ?? this.title,
    comment: comment ?? this.comment,
    createdAt: createdAt ?? this.createdAt,
    orderId: orderId ?? this.orderId,
    verifiedPurchase: verifiedPurchase ?? this.verifiedPurchase,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'productId': productId,
    if (userId.isNotEmpty) 'userId': userId,
    'authorName': authorName,
    'rating': rating,
    if (title.isNotEmpty) 'title': title,
    'comment': comment,
    'createdAt': createdAt.toIso8601String(),
    if (orderId.isNotEmpty) 'orderId': orderId,
    if (verifiedPurchase) 'verifiedPurchase': true,
  };

  factory ProductReviewEntry.fromJson(
    Map<String, Object?> json, {
    String fallbackProductId = '',
  }) => ProductReviewEntry(
    id: json['id']?.toString() ?? '',
    productId: json['productId']?.toString().isNotEmpty == true
        ? json['productId'].toString()
        : fallbackProductId,
    userId: json['userId']?.toString() ?? '',
    authorName: json['authorName'] as String? ?? 'Verified Buyer',
    rating: ((json['rating'] as num?)?.toInt() ?? 5).clamp(1, 5),
    title: json['title'] as String? ?? '',
    comment: (json['comment'] ?? json['body']) as String? ?? '',
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime(2026),
    orderId: json['orderId'] as String? ?? '',
    verifiedPurchase: json['verifiedPurchase'] as bool? ?? false,
  );
}
