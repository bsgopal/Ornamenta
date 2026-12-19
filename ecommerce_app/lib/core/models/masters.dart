import 'package:flutter/material.dart';

String _masterStr(
  Map<String, dynamic> primary,
  Map<String, dynamic> secondary,
  List<String> keys,
) {
  for (final k in keys) {
    final v = primary[k] ?? secondary[k];
    if (v != null && v.toString().trim().isNotEmpty) {
      return v.toString().trim();
    }
  }
  return '';
}

int? _masterInt(
  Map<String, dynamic> primary,
  Map<String, dynamic> secondary,
  List<String> keys,
) {
  for (final k in keys) {
    final v = primary[k] ?? secondary[k];
    if (v is num) return v.toInt();
    if (v is String && v.trim().isNotEmpty) {
      final parsed = num.tryParse(v.trim());
      if (parsed != null) return parsed.toInt();
    }
  }
  return null;
}

double? _masterDouble(
  Map<String, dynamic> primary,
  Map<String, dynamic> secondary,
  List<String> keys,
) {
  for (final k in keys) {
    final v = primary[k] ?? secondary[k];
    if (v is num) return v.toDouble();
    if (v is String && v.trim().isNotEmpty) {
      final parsed = double.tryParse(v.trim());
      if (parsed != null) return parsed;
    }
  }
  return null;
}

/// Brand Master: Jewellery House / Sub-brand labels (e.g. Aurelle Heritage, Aura Diamonds).
class BrandMasterEntry {
  const BrandMasterEntry({
    required this.id,
    required this.name,
    this.slug = '',
    this.shortCode = '',
    this.isActive = true,
  });

  final String id;
  final String name;
  final String slug;
  final String shortCode;
  final bool isActive;

  factory BrandMasterEntry.fromJson(Map<String, dynamic> json) {
    final name = (json['name'] ?? '').toString();
    return BrandMasterEntry(
      id: (json['id'] ?? '').toString(),
      name: name,
      slug: (json['slug'] ?? '').toString(),
      shortCode: (json['shortCode'] ?? json['code'] ?? '').toString(),
      isActive: json['isActive'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'slug': slug,
    'shortCode': shortCode,
    'isActive': isActive,
  };
}

/// Design / Category Master mapped to Item -> auto Metal / Purity / HSN.
class CategoryMasterEntry {
  const CategoryMasterEntry({
    required this.id,
    required this.name,
    this.slug = '',
    this.shortCode = '',
    this.iconEmoji = '',
    this.displayOrder = 1,
    this.isVisible = true,
    this.itemId = '',
    this.itemName = '',
    this.metalName = '',
    this.purityKarat = '',
    this.hsnCode = '',
  });

  final String id;
  final String name;
  final String slug;
  final String shortCode;
  final String iconEmoji;
  final int displayOrder;
  final bool isVisible;
  final String itemId;
  final String itemName;
  final String metalName;
  final String purityKarat;
  final String hsnCode;

  factory CategoryMasterEntry.fromJson(Map<String, dynamic> json) {
    return CategoryMasterEntry(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      shortCode: (json['shortCode'] ?? '').toString(),
      iconEmoji: (json['iconEmoji'] ?? '').toString(),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 1,
      isVisible: json['isVisible'] != false,
      itemId: (json['itemId'] ?? '').toString(),
      itemName: (json['itemName'] ?? '').toString(),
      metalName: (json['metalName'] ?? '').toString(),
      purityKarat: (json['purityKarat'] ?? '').toString(),
      hsnCode: (json['hsnCode'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'slug': slug,
    'shortCode': shortCode,
    'iconEmoji': iconEmoji,
    'displayOrder': displayOrder,
    'isVisible': isVisible,
    'itemId': itemId,
    'itemName': itemName,
    'metalName': metalName,
    'purityKarat': purityKarat,
    'hsnCode': hsnCode,
  };
}

/// Item Master (e.g. Necklace, Ring, Bangle, Bracelet) linked to Metal (auto Purity + HSN).
class ItemMasterEntry {
  const ItemMasterEntry({
    required this.id,
    required this.name,
    this.shortCode = '',
    this.metalId = '',
    this.metalName = '',
    this.purityKarat = '',
    this.hsnCode = '',
    this.description = '',
    this.isActive = true,
  });

  final String id;
  final String name;
  final String shortCode;
  final String metalId;
  final String metalName;
  final String purityKarat;
  final String hsnCode;
  final String description;
  final bool isActive;

  factory ItemMasterEntry.fromJson(Map<String, dynamic> json) {
    final payload = json['payload'] is Map
        ? Map<String, dynamic>.from(json['payload'] as Map)
        : json;
    return ItemMasterEntry(
      id: (json['id'] ?? '').toString(),
      name: _masterStr(json, payload, ['name', 'Name', 'ItemName']),
      shortCode: _masterStr(payload, json, ['shortCode', 'ShortCode', 'code', 'Code']),
      metalId: _masterStr(payload, json, ['metalId', 'MetalId']),
      metalName: _masterStr(payload, json, ['metalName', 'MetalName']),
      purityKarat: _masterStr(payload, json, ['purityKarat', 'PurityKarat']),
      hsnCode: _masterStr(payload, json, ['hsnCode', 'HsnCode']),
      description: _masterStr(payload, json, ['description', 'Description']),
      isActive: json['isActive'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': shortCode,
    'name': name,
    'isActive': isActive,
    'payload': {
      'shortCode': shortCode,
      'metalId': metalId,
      'metalName': metalName,
      'purityKarat': purityKarat,
      'hsnCode': hsnCode,
      'description': description,
    },
  };
}

/// Item Design / Family Master (e.g. Temple Nakshi, Choker, Jhumka, Mangalsutra, Tennis Bracelet).
class ItemDesignMasterEntry {
  const ItemDesignMasterEntry({
    required this.id,
    required this.name,
    this.code = '',
    this.categoryName = '',
    this.description = '',
    this.isActive = true,
  });

  final String id;
  final String name;
  final String code;
  final String categoryName;
  final String description;
  final bool isActive;

  factory ItemDesignMasterEntry.fromJson(Map<String, dynamic> json) {
    final payload = json['payload'] is Map
        ? Map<String, dynamic>.from(json['payload'] as Map)
        : json;
    return ItemDesignMasterEntry(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      code: (json['code'] ?? payload['code'] ?? '').toString(),
      categoryName: (payload['categoryName'] ?? '').toString(),
      description: (payload['description'] ?? '').toString(),
      isActive: json['isActive'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'name': name,
    'isActive': isActive,
    'payload': {
      'code': code,
      'categoryName': categoryName,
      'description': description,
    },
  };
}

/// HSN and GST Tax Master Entry.
class HsnMasterEntry {
  const HsnMasterEntry({
    this.id = '',
    required this.code,
    required this.description,
    required this.categoryName,
    this.gstPercent = 0.0,
    this.cgstPercent = 0.0,
    this.sgstPercent = 0.0,
    this.igstPercent = 0.0,
    this.isActive = true,
  });

  final String id;
  final String code;
  final String description;
  final String categoryName;
  final double gstPercent;
  final double cgstPercent;
  final double sgstPercent;
  final double igstPercent;
  final bool isActive;

  factory HsnMasterEntry.fromJson(Map<String, dynamic> json) {
    final payload = json['payload'] is Map
        ? Map<String, dynamic>.from(json['payload'] as Map)
        : json;
    final code = _masterStr(json, payload, ['code', 'Code', 'HsnCode']);
    final gst = _masterDouble(payload, json, ['gstPercent', 'GstPercent']) ?? 0.0;
    return HsnMasterEntry(
      id: (json['id'] ?? code).toString(),
      code: code,
      description: _masterStr(payload, json, ['description', 'Description']),
      categoryName: _masterStr(payload, json, ['categoryName', 'CategoryName', 'Name']),
      gstPercent: gst,
      cgstPercent: _masterDouble(payload, json, ['cgstPercent', 'CgstPercent']) ?? gst / 2,
      sgstPercent: _masterDouble(payload, json, ['sgstPercent', 'SgstPercent']) ?? gst / 2,
      igstPercent: _masterDouble(payload, json, ['igstPercent', 'IgstPercent']) ?? gst,
      isActive: json['isActive'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id.isEmpty ? 'hsn-${code.replaceAll(RegExp(r"\s+"), "-")}' : id,
    'code': code,
    'name': categoryName.isNotEmpty
        ? categoryName
        : (description.isNotEmpty ? description : code),
    'isActive': isActive,
    'payload': {
      'code': code,
      'description': description,
      'categoryName': categoryName,
      'gstPercent': gstPercent,
      'cgstPercent': cgstPercent,
      'sgstPercent': sgstPercent,
      'igstPercent': igstPercent,
    },
  };
}

/// Metal Master: Name + Short Code + optional Icon + Purity + HSN (NO Symbol Au/Ag & NO fixed rate).
class MetalMasterEntry {
  const MetalMasterEntry({
    required this.id,
    required this.name,
    this.shortCode = '',
    this.iconEmoji = '',
    this.purityId = '',
    this.purityKarat = '',
    this.hsnId = '',
    this.hsnCode = '',
    this.symbol = '',
    this.densityGcm3 = 0.0,
    this.currentRatePerGram = 0.0,
    this.colorHex = '',
    this.isActive = true,
  });

  final String id;
  final String name;
  final String shortCode;
  final String iconEmoji;
  final String purityId;
  final String purityKarat;
  final String hsnId;
  final String hsnCode;
  final String symbol;
  final double densityGcm3;
  final double currentRatePerGram;
  final String colorHex;
  final bool isActive;

  Color get color {
    final trimmed = colorHex.trim();
    if (trimmed.isEmpty) return Colors.transparent;
    final cleaned = trimmed.replaceFirst('#', '0xFF');
    return Color(int.tryParse(cleaned) ?? 0x00000000);
  }

  factory MetalMasterEntry.fromJson(Map<String, dynamic> json) {
    final payload = json['payload'] is Map
        ? Map<String, dynamic>.from(json['payload'] as Map)
        : json;
    final sc = _masterStr(json, payload, ['code', 'shortCode', 'ShortCode', 'Code']);
    return MetalMasterEntry(
      id: (json['id'] ?? '').toString(),
      name: _masterStr(json, payload, ['name', 'Name', 'MetalName']),
      shortCode: sc,
      iconEmoji: _masterStr(payload, json, ['iconEmoji', 'IconEmoji']),
      purityId: _masterStr(payload, json, ['purityId', 'PurityId']),
      purityKarat: _masterStr(payload, json, ['purityKarat', 'PurityKarat']),
      hsnId: _masterStr(payload, json, ['hsnId', 'HsnId']),
      hsnCode: _masterStr(payload, json, ['hsnCode', 'HsnCode']),
      symbol: (payload['symbol'] ?? '').toString(),
      densityGcm3: _masterDouble(payload, json, ['densityGcm3', 'DensityGcm3']) ?? 0.0,
      currentRatePerGram: _masterDouble(payload, json, ['currentRatePerGram', 'CurrentRatePerGram']) ?? 0.0,
      colorHex: _masterStr(payload, json, ['colorHex', 'ColorHex']),
      isActive: json['isActive'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': shortCode,
    'name': name,
    'isActive': isActive,
    'payload': {
      'shortCode': shortCode,
      'iconEmoji': iconEmoji,
      'purityId': purityId,
      'purityKarat': purityKarat,
      'hsnId': hsnId,
      'hsnCode': hsnCode,
      'colorHex': colorHex,
    },
  };

  MetalMasterEntry copyWith({
    String? name,
    String? shortCode,
    String? iconEmoji,
    String? purityId,
    String? purityKarat,
    String? hsnId,
    String? hsnCode,
    String? symbol,
    double? densityGcm3,
    double? currentRatePerGram,
    String? colorHex,
    bool? isActive,
  }) {
    return MetalMasterEntry(
      id: id,
      name: name ?? this.name,
      shortCode: shortCode ?? this.shortCode,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      purityId: purityId ?? this.purityId,
      purityKarat: purityKarat ?? this.purityKarat,
      hsnId: hsnId ?? this.hsnId,
      hsnCode: hsnCode ?? this.hsnCode,
      symbol: symbol ?? this.symbol,
      densityGcm3: densityGcm3 ?? this.densityGcm3,
      currentRatePerGram: currentRatePerGram ?? this.currentRatePerGram,
      colorHex: colorHex ?? this.colorHex,
      isActive: isActive ?? this.isActive,
    );
  }
}

/// Purity Master: 24K (999), 22K (916), 18K (750), 14K (585), Platinum 950.
class PurityMasterEntry {
  const PurityMasterEntry({
    required this.id,
    required this.metalId,
    required this.name,
    required this.karat,
    required this.fineness,
    required this.hallmarkStandard,
    this.description = '',
    this.isActive = true,
  });

  final String id;
  final String metalId;
  final String name;
  final String karat;
  final int fineness; // e.g. 916 for 22K
  final String hallmarkStandard; // e.g. 'BIS 916'
  final String description;
  final bool isActive;

  factory PurityMasterEntry.fromJson(Map<String, dynamic> json) {
    final payload = json['payload'] is Map
        ? Map<String, dynamic>.from(json['payload'] as Map)
        : json;
    return PurityMasterEntry(
      id: (json['id'] ?? '').toString(),
      metalId: _masterStr(payload, json, ['metalId', 'MetalId']),
      name: _masterStr(json, payload, ['name', 'Name', 'PurityName']),
      karat: _masterStr(payload, json, ['karat', 'Karat', 'ShortCode', 'shortCode', 'code', 'Code']),
      fineness: _masterInt(payload, json, ['fineness', 'Fineness']) ?? 0,
      hallmarkStandard: _masterStr(payload, json, ['hallmarkStandard', 'HallmarkStandard']),
      description: _masterStr(payload, json, ['description', 'Description']),
      isActive: json['isActive'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': karat,
    'name': name,
    'isActive': isActive,
    'payload': {
      'metalId': metalId,
      'karat': karat,
      'fineness': fineness,
      'hallmarkStandard': hallmarkStandard,
      'description': description,
    },
  };

  PurityMasterEntry copyWith({
    String? metalId,
    String? name,
    String? karat,
    int? fineness,
    String? hallmarkStandard,
    String? description,
    bool? isActive,
  }) {
    return PurityMasterEntry(
      id: id,
      metalId: metalId ?? this.metalId,
      name: name ?? this.name,
      karat: karat ?? this.karat,
      fineness: fineness ?? this.fineness,
      hallmarkStandard: hallmarkStandard ?? this.hallmarkStandard,
      description: description ?? this.description,
      isActive: isActive ?? this.isActive,
    );
  }
}

/// Shade & Finish Master: High Polish, Antique, Rose, White, Matte, Two-Tone.
class ShadeMasterEntry {
  const ShadeMasterEntry({
    required this.id,
    required this.name,
    required this.finishType,
    required this.colorHex,
    this.isBestseller = false,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String finishType;
  final String colorHex;
  final bool isBestseller;
  final bool isActive;

  Color get color {
    final trimmed = colorHex.trim();
    if (trimmed.isEmpty) return Colors.transparent;
    final cleaned = trimmed.replaceFirst('#', '0xFF');
    return Color(int.tryParse(cleaned) ?? 0x00000000);
  }

  factory ShadeMasterEntry.fromJson(Map<String, dynamic> json) {
    final payload = json['payload'] is Map
        ? Map<String, dynamic>.from(json['payload'] as Map)
        : json;
    return ShadeMasterEntry(
      id: (json['id'] ?? '').toString(),
      name: _masterStr(json, payload, ['name', 'Name', 'ShadeName']),
      finishType: _masterStr(payload, json, ['finishType', 'FinishType']),
      colorHex: _masterStr(payload, json, ['colorHex', 'ColorHex']),
      isBestseller: (payload['isBestseller'] ?? json['isBestseller']) == true,
      isActive: json['isActive'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': name,
    'name': name,
    'isActive': isActive,
    'payload': {
      'finishType': finishType,
      'colorHex': colorHex,
      'isBestseller': isBestseller,
    },
  };

  ShadeMasterEntry copyWith({
    String? name,
    String? finishType,
    String? colorHex,
    bool? isBestseller,
    bool? isActive,
  }) {
    return ShadeMasterEntry(
      id: id,
      name: name ?? this.name,
      finishType: finishType ?? this.finishType,
      colorHex: colorHex ?? this.colorHex,
      isBestseller: isBestseller ?? this.isBestseller,
      isActive: isActive ?? this.isActive,
    );
  }
}

/// Floor & Vault Location Master: Showroom Ground Floor, Counter A, Strongroom Vault.
class LocationMasterEntry {
  const LocationMasterEntry({
    required this.id,
    required this.code,
    required this.name,
    required this.areaType, // 'Showroom Floor', 'Counter Display', 'Strongroom Vault'
    this.capacityKg = 0.0,
    this.securityLevel = '',
    this.isActive = true,
  });

  final String id;
  final String code;
  final String name;
  final String areaType;
  final double capacityKg;
  final String securityLevel;
  final bool isActive;

  factory LocationMasterEntry.fromJson(Map<String, dynamic> json) {
    final payload = json['payload'] is Map
        ? Map<String, dynamic>.from(json['payload'] as Map)
        : json;
    return LocationMasterEntry(
      id: (json['id'] ?? '').toString(),
      code: _masterStr(json, payload, ['code', 'Code', 'shortCode', 'ShortCode']),
      name: _masterStr(json, payload, ['name', 'Name', 'FloorName']),
      areaType: _masterStr(payload, json, ['areaType', 'AreaType']),
      capacityKg: _masterDouble(payload, json, ['capacityKg', 'CapacityKg']) ?? 0.0,
      securityLevel: _masterStr(payload, json, ['securityLevel', 'SecurityLevel']),
      isActive: json['isActive'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'name': name,
    'isActive': isActive,
    'payload': {
      'code': code,
      'areaType': areaType,
      'capacityKg': capacityKg,
      'securityLevel': securityLevel,
    },
  };

  LocationMasterEntry copyWith({
    String? code,
    String? name,
    String? areaType,
    double? capacityKg,
    String? securityLevel,
    bool? isActive,
  }) {
    return LocationMasterEntry(
      id: id,
      code: code ?? this.code,
      name: name ?? this.name,
      areaType: areaType ?? this.areaType,
      capacityKg: capacityKg ?? this.capacityKg,
      securityLevel: securityLevel ?? this.securityLevel,
      isActive: isActive ?? this.isActive,
    );
  }
}

/// Stone & Diamond Master: Diamond 4Cs, Rubies, Emeralds, Pearls, Certification.
class StoneMasterEntry {
  const StoneMasterEntry({
    required this.id,
    required this.stoneType, // 'Natural Diamond', 'Lab Grown', 'Ruby', 'Emerald', 'Sapphire'
    required this.clarity,   // 'VVS1', 'VS1', 'SI1', 'FL'
    required this.colorGrade,// 'D-F (Colorless)', 'G-H (Near Colorless)'
    required this.cutGrade,  // 'Excellent', 'Very Good', 'Ideal'
    required this.defaultCertAgency, // 'IGI', 'GIA', 'SGL'
    this.isActive = true,
  });

  final String id;
  final String stoneType;
  final String clarity;
  final String colorGrade;
  final String cutGrade;
  final String defaultCertAgency;
  final bool isActive;

  String get displayLabel => '$stoneType${clarity.isNotEmpty ? ' · $clarity' : ''}${colorGrade.isNotEmpty ? ' ($colorGrade)' : ''}';

  factory StoneMasterEntry.fromJson(Map<String, dynamic> json) {
    final payload = json['payload'] is Map
        ? Map<String, dynamic>.from(json['payload'] as Map)
        : json;
    return StoneMasterEntry(
      id: (json['id'] ?? '').toString(),
      stoneType: _masterStr(payload, json, ['stoneType', 'StoneType', 'Name', 'name']),
      clarity: _masterStr(payload, json, ['clarity', 'Clarity']),
      colorGrade: _masterStr(payload, json, ['colorGrade', 'ColorGrade']),
      cutGrade: _masterStr(payload, json, ['cutGrade', 'CutGrade']),
      defaultCertAgency: _masterStr(payload, json, ['defaultCertAgency', 'DefaultCertAgency']),
      isActive: json['isActive'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': defaultCertAgency,
    'name': stoneType,
    'isActive': isActive,
    'payload': {
      'stoneType': stoneType,
      'clarity': clarity,
      'colorGrade': colorGrade,
      'cutGrade': cutGrade,
      'defaultCertAgency': defaultCertAgency,
    },
  };

  StoneMasterEntry copyWith({
    String? stoneType,
    String? clarity,
    String? colorGrade,
    String? cutGrade,
    String? defaultCertAgency,
    bool? isActive,
  }) {
    return StoneMasterEntry(
      id: id,
      stoneType: stoneType ?? this.stoneType,
      clarity: clarity ?? this.clarity,
      colorGrade: colorGrade ?? this.colorGrade,
      cutGrade: cutGrade ?? this.cutGrade,
      defaultCertAgency: defaultCertAgency ?? this.defaultCertAgency,
      isActive: isActive ?? this.isActive,
    );
  }
}

/// Size & Dimension Master: Rings (6-30), Bangles (2.2-2.10), Chains (16"-30").
class SizeMasterEntry {
  const SizeMasterEntry({
    required this.id,
    required this.category, // 'Ring', 'Bangle', 'Chain / Necklace'
    required this.sizeLabel, // '14', '2.4', '18 inches'
    required this.standardMm,// '17.2 mm diameter'
    this.gender = '',
    this.isActive = true,
  });

  final String id;
  final String category;
  final String sizeLabel;
  final String standardMm;
  final String gender;
  final bool isActive;

  factory SizeMasterEntry.fromJson(Map<String, dynamic> json) {
    final payload = json['payload'] is Map
        ? Map<String, dynamic>.from(json['payload'] as Map)
        : json;
    return SizeMasterEntry(
      id: (json['id'] ?? '').toString(),
      category: _masterStr(payload, json, ['category', 'Category', 'ItemName', 'itemName']),
      sizeLabel: _masterStr(payload, json, ['sizeLabel', 'SizeLabel', 'Name', 'name']),
      standardMm: _masterStr(payload, json, ['standardMm', 'StandardMm']),
      gender: _masterStr(payload, json, ['gender', 'Gender']),
      isActive: json['isActive'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': category,
    'name': sizeLabel,
    'isActive': isActive,
    'payload': {
      'category': category,
      'sizeLabel': sizeLabel,
      'standardMm': standardMm,
      'gender': gender,
    },
  };

  SizeMasterEntry copyWith({
    String? category,
    String? sizeLabel,
    String? standardMm,
    String? gender,
    bool? isActive,
  }) {
    return SizeMasterEntry(
      id: id,
      category: category ?? this.category,
      sizeLabel: sizeLabel ?? this.sizeLabel,
      standardMm: standardMm ?? this.standardMm,
      gender: gender ?? this.gender,
      isActive: isActive ?? this.isActive,
    );
  }
}
